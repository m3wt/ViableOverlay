// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import Carbon
import ViableOverlayCore

struct HotKeyCombo {
    let keyCode: UInt32
    let modifiers: UInt32
}

final class GlobalHotKey {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var handler: (() -> Void)?

    func register(combo: HotKeyCombo, handler: @escaping () -> Void) {
        unregister()
        self.handler = handler

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData -> OSStatus in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                let me = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
                me.handler?()
                return noErr
            },
            1,
            &eventType,
            selfPtr,
            &handlerRef
        )

        guard status == noErr else {
            dbg("[HotKey] InstallEventHandler failed: \(status)")
            return
        }

        let hotKeyID = EventHotKeyID(signature: 0x564F_484B, id: 1) // "VOHK"
        let regStatus = RegisterEventHotKey(
            combo.keyCode,
            combo.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        if regStatus != noErr {
            dbg("[HotKey] RegisterEventHotKey failed: \(regStatus) — shortcut may conflict")
        }
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        if let ref = handlerRef {
            RemoveEventHandler(ref)
            handlerRef = nil
        }
        handler = nil
    }

    deinit {
        unregister()
    }
}
