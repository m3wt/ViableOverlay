// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import Foundation
import IOKit.hid
import ViableOverlayCore

// Viable keyboard HID usage page/usage for raw HID interface
private let kViableUsagePage: Int = 0xFF61
private let kViableUsage: Int = 0x62

final class HIDManager {
    // Called on main thread when a report arrives from the device
    var onReport: ((Data) -> Void)?
    // Called when device connects/disconnects
    var onConnect: (() -> Void)?
    var onDisconnect: (() -> Void)?

    private let manager: IOHIDManager
    private var device: IOHIDDevice?
    // Must be kept alive for the lifetime of the device connection
    private var reportBuf: UnsafeMutablePointer<UInt8>?

    init() {
        manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    func start() {
        dbg("[HIDManager] start() called")
        let matching: [String: Any] = [
            kIOHIDPrimaryUsagePageKey: kViableUsagePage,
            kIOHIDPrimaryUsageKey: kViableUsage,
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

        let matchCtx = Unmanaged.passUnretained(self).toOpaque()

        IOHIDManagerRegisterDeviceMatchingCallback(manager, { ctx, result, sender, device in
            guard let ctx else { return }
            let mgr = Unmanaged<HIDManager>.fromOpaque(ctx).takeUnretainedValue()
            mgr.deviceConnected(device)
        }, matchCtx)

        IOHIDManagerRegisterDeviceRemovalCallback(manager, { ctx, result, sender, device in
            guard let ctx else { return }
            let mgr = Unmanaged<HIDManager>.fromOpaque(ctx).takeUnretainedValue()
            mgr.deviceDisconnected(device)
        }, matchCtx)

        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        let openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        dbg("[HIDManager] IOHIDManagerOpen result: \(openResult)")
    }

    func stop() {
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    }

    func send(_ data: Data) {
        guard let device else { return }
        var report = [UInt8](repeating: 0, count: 32)
        let bytes = [UInt8](data)
        let count = min(bytes.count, 32)
        report.replaceSubrange(0..<count, with: bytes[0..<count])
        IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, CFIndex(0), report, report.count)
    }

    // MARK: - Private

    private func deviceConnected(_ device: IOHIDDevice) {
        dbg("[HIDManager] deviceConnected callback fired")
        guard self.device == nil else {
            dbg("[HIDManager] Already have a device, ignoring")
            return
        }

        let result = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        dbg("[HIDManager] IOHIDDeviceOpen result: \(result)")
        guard result == kIOReturnSuccess else {
            return
        }

        self.device = device

        // Allocate report buffer and keep it alive as an instance variable
        let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: 32)
        buf.initialize(repeating: 0, count: 32)
        self.reportBuf = buf

        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(
            device,
            buf,
            32,
            { ctx, result, sender, reportType, reportID, report, reportLength in
                guard let ctx else { return }
                let mgr = Unmanaged<HIDManager>.fromOpaque(ctx).takeUnretainedValue()
                let data = Data(bytes: report, count: reportLength)
                mgr.onReport?(data)
            },
            ctx
        )

        dbg("[HIDManager] Device connected, calling onConnect")
        onConnect?()
    }

    private func deviceDisconnected(_ device: IOHIDDevice) {
        guard self.device == device else { return }
        IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        reportBuf?.deallocate()
        reportBuf = nil
        self.device = nil
        dbg("[HIDManager] Device disconnected")
        onDisconnect?()
    }
}
