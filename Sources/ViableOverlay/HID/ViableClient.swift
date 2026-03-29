// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import Foundation
import SWCompression
import ViableOverlayCore

// Viable protocol constants
private let kViableWrapper: UInt8 = 0xDD
private let kViableCmd: UInt8 = 0xDF
private let kViableCmdLayerStateGet: UInt8 = 0x16
private let kViableErrorCode: UInt8 = 0xFF
private let kViaProtocol: UInt8 = 0xFE
private let kNonceLength: Int = 20
private let kReportSize: Int = 32

enum ViableError: Error {
    case notConnected
    case timeout
    case invalidResponse
    case deviceError(UInt8)
    case bootstrapFailed
}

@MainActor
final class ViableClient {
    private let hid: HIDManager
    private var clientID: UInt32 = 0
    private var isBootstrapped = false

    // Pending async continuation waiting for next HID report
    private var pendingContinuation: CheckedContinuation<Data, Error>?
    // Timeout task — cancelled when response arrives to prevent stale firings
    private var timeoutTask: Task<Void, Never>?

    init(hid: HIDManager) {
        self.hid = hid
        hid.onReport = { [weak self] data in
            self?.handleReport(data)
        }
    }

    // MARK: - Helpers

    private func ensureBootstrapped() async throws {
        if !isBootstrapped { try await bootstrap() }
    }

    /// Build a 32-byte wrapped command with clientID, protocol byte, and sub-command pre-filled.
    private func buildWrapped(proto: UInt8, command: UInt8) -> Data {
        var p = Data(repeating: 0, count: kReportSize)
        p[0] = kViableWrapper
        withUnsafeBytes(of: clientID.littleEndian) { p.replaceSubrange(1..<5, with: $0) }
        p[5] = proto
        p[6] = command
        return p
    }

    // MARK: - Public API

    /// Obtain a client_id from the keyboard via nonce handshake.
    func bootstrap() async throws {
        var p = Data(repeating: 0, count: kReportSize)
        p[0] = kViableWrapper
        // bytes 1-4: sub-command 0x00000000 LE
        // bytes 5-24: 20-byte random nonce
        var nonce = [UInt8](repeating: 0, count: kNonceLength)
        guard SecRandomCopyBytes(kSecRandomDefault, kNonceLength, &nonce) == errSecSuccess else {
            throw ViableError.bootstrapFailed
        }
        p.replaceSubrange(5..<(5 + kNonceLength), with: nonce)

        let r = try await sendCommand(p)

        guard r.count >= kReportSize, r[0] == kViableWrapper else {
            throw ViableError.invalidResponse
        }

        // Verify nonce echo at bytes 5-24
        let echoNonce = [UInt8](r[5..<(5 + kNonceLength)])
        guard echoNonce == nonce else {
            throw ViableError.bootstrapFailed
        }

        // client_id: 4 bytes LE at offset 25
        clientID = r[25..<29].withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }
        clientID = UInt32(littleEndian: clientID)

        isBootstrapped = true
        dbg("[ViableClient] Bootstrap ok, clientID=\(clientID)")
    }

    /// Query current active layer (highest set bit in 32-bit layer_state mask).
    func layerStateGet() async throws -> Int {
        try await ensureBootstrapped()

        let r = try await sendCommand(buildWrapped(proto: kViableCmd, command: kViableCmdLayerStateGet))

        guard r.count >= kReportSize, r[0] == kViableWrapper else {
            throw ViableError.invalidResponse
        }
        if r[5] == kViableErrorCode {
            isBootstrapped = false
            throw ViableError.deviceError(r[5])
        }
        guard r[5] == kViableCmd, r[6] == kViableCmdLayerStateGet else {
            throw ViableError.invalidResponse
        }

        var state: UInt32 = r[7..<11].withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }
        state = UInt32(littleEndian: state)
        if state == 0 { return 0 }
        return Int(state.bitWidth) - 1 - state.leadingZeroBitCount
    }

    // MARK: - Viable Definition commands (0x0D / 0x0E)

    /// Query the total size (in bytes) of the LZMA-compressed keyboard definition.
    func getDefinitionSize() async throws -> UInt32 {
        try await ensureBootstrapped()
        let r = try await sendCommand(buildWrapped(proto: kViableCmd, command: 0x0D))
        guard r[5] == kViableCmd, r[6] == 0x0D else { throw ViableError.invalidResponse }
        let size = r[7..<11].withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }
        return UInt32(littleEndian: size)
    }

    /// Download one 22-byte chunk of the LZMA definition blob.
    private func getDefinitionChunk(offset: UInt16) async throws -> Data {
        var p = buildWrapped(proto: kViableCmd, command: 0x0E)
        p[7] = UInt8(offset & 0xFF)  // offset_lo
        p[8] = UInt8(offset >> 8)    // offset_hi
        p[9] = 22                    // max payload through wrapper
        let r = try await sendCommand(p)
        guard r[5] == kViableCmd, r[6] == 0x0E else { throw ViableError.invalidResponse }
        let actual = Int(r[9])
        guard actual > 0 else { return Data() }
        return r[10..<(10 + min(actual, 22))]
    }

    /// Download the full LZMA blob and return the decompressed JSON data.
    func downloadDefinition() async throws -> Data {
        try await ensureBootstrapped()
        let totalSize = try await getDefinitionSize()
        guard totalSize > 0 else { throw ViableError.invalidResponse }

        var blob = Data(capacity: Int(totalSize))
        var offset: UInt16 = 0
        while UInt32(offset) < totalSize {
            let chunk = try await getDefinitionChunk(offset: offset)
            guard !chunk.isEmpty else { break }
            blob.append(chunk)
            offset += UInt16(chunk.count)
        }
        dbg("[ViableClient] Downloaded definition: \(blob.count) LZMA bytes")
        return try decompressLZMAAlone(blob)
    }

    private func decompressLZMAAlone(_ data: Data) throws -> Data {
        guard data.count > 13 else { throw ViableError.invalidResponse }
        do {
            let result = try LZMA.decompress(data: data)
            dbg("[ViableClient] Decompressed to \(result.count) JSON bytes")
            return result
        } catch {
            throw ViableError.invalidResponse
        }
    }

    // MARK: - Fragment commands (0x18 / 0x19)

    /// Hardware-detected fragment IDs — one byte per instance, 0xFF = no detection.
    func getFragmentHardware() async throws -> [UInt8] {
        return try await fetchFragmentResponse(command: 0x18)
    }

    /// EEPROM-saved fragment selections — one byte per instance, 0xFF = no selection.
    func getFragmentSelections() async throws -> [UInt8] {
        return try await fetchFragmentResponse(command: 0x19)
    }

    private func fetchFragmentResponse(command: UInt8) async throws -> [UInt8] {
        try await ensureBootstrapped()
        let r = try await sendCommand(buildWrapped(proto: kViableCmd, command: command))
        guard r[5] == kViableCmd, r[6] == command else { throw ViableError.invalidResponse }
        let count = Int(r[7])
        guard count > 0, r.count >= 8 + count else { return [] }
        return [UInt8](r[8..<(8 + count)])
    }

    // MARK: - VIA commands (0xFE protocol)

    /// Query the number of dynamic keymap layers configured in firmware.
    func viaGetLayerCount() async throws -> Int {
        try await ensureBootstrapped()
        let r = try await sendCommand(buildWrapped(proto: kViaProtocol, command: 0x11))
        guard r[5] == kViaProtocol, r[6] == 0x11 else { throw ViableError.invalidResponse }
        return max(1, Int(r[7]))
    }

    /// Query the switch matrix state. Returns one byte per row; each bit = one column.
    func viaGetMatrixState(rows: Int) async throws -> [UInt8] {
        try await ensureBootstrapped()
        var p = buildWrapped(proto: kViaProtocol, command: 0x02)
        p[7] = 0x03 // id_switch_matrix_state
        p[8] = 0    // row offset
        let r = try await sendCommand(p)
        guard r[5] == kViaProtocol, r[6] == 0x02, r[7] == 0x03 else {
            throw ViableError.invalidResponse
        }
        let end = min(9 + rows, r.count)
        guard end > 9 else { return [] }
        return [UInt8](r[9..<end])
    }

    /// Fetch up to 22 bytes of the VIA keymap buffer at `offset` (byte offset, big-endian in protocol).
    func viaGetKeymapBuffer(offset: UInt16) async throws -> Data {
        try await ensureBootstrapped()
        var p = buildWrapped(proto: kViaProtocol, command: 0x12)
        p[7] = UInt8(offset >> 8)    // offset_hi
        p[8] = UInt8(offset & 0xFF)  // offset_lo
        p[9] = 22                    // size (max safe through wrapper)
        let r = try await sendCommand(p)
        guard r[5] == kViaProtocol, r[6] == 0x12 else { throw ViableError.invalidResponse }
        let actual = Int(r[9])
        guard actual > 0 else { return Data() }
        return r[10..<(10 + min(actual, 22))]
    }

    // MARK: - Private

    private func sendCommand(_ payload: Data) async throws -> Data {
        guard pendingContinuation == nil else {
            throw ViableError.notConnected
        }

        return try await withCheckedThrowingContinuation { continuation in
            pendingContinuation = continuation
            hid.send(payload)

            // Timeout: cancelled if a response arrives first, so it never fires
            // against a different command's continuation.
            timeoutTask = Task { [weak self] in
                do {
                    try await Task.sleep(nanoseconds: 500_000_000)
                    guard let self else { return }
                    if let cont = self.pendingContinuation {
                        self.pendingContinuation = nil
                        cont.resume(throwing: ViableError.timeout)
                    }
                } catch {
                    // Cancelled — response already received, nothing to do
                }
            }
        }
    }

    private func handleReport(_ data: Data) {
        // Cancel the timeout immediately so it cannot fire against a future command
        timeoutTask?.cancel()
        timeoutTask = nil
        guard let cont = pendingContinuation else { return }
        pendingContinuation = nil
        cont.resume(returning: data)
    }
}

