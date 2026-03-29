// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import Foundation

public func dbg(_ msg: String) {
    let line = "\(msg)\n"
    // Write to both stdout and a log file so we always capture it
    print(line, terminator: "")
    try? line.appendToFile(at: "/tmp/viable-overlay.log")
}

extension String {
    func appendToFile(at path: String) throws {
        let url = URL(fileURLWithPath: path)
        if let data = self.data(using: .utf8) {
            if let fh = try? FileHandle(forWritingTo: url) {
                fh.seekToEndOfFile()
                fh.write(data)
                try? fh.close()
            } else {
                try data.write(to: url)
            }
        }
    }
}
