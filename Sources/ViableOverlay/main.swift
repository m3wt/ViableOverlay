// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import AppKit
import ViableOverlayCore

// MARK: - Entry Point

let state = AppState()
let appDelegate = AppDelegate(state: state)

let app = NSApplication.shared
app.delegate = appDelegate
app.run()
