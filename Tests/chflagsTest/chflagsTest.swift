// Modernized by Robert "r0ml" Lefkowitz <r0ml@liberally.net> in 2025
// from a file containing the following notice:

/*
# Copyright 2017 Shivansh Rai
# All rights reserved.
#
# Redistribution and use in source and binary forms, with or without
# modification, are permitted provided that the following conditions
# are met:
# 1. Redistributions of source code must retain the above copyright
#    notice, this list of conditions and the following disclaimer.
# 2. Redistributions in binary form must reproduce the above copyright
#    notice, this list of conditions and the following disclaimer in the
#    documentation and/or other materials provided with the distribution.
#
# THIS SOFTWARE IS PROVIDED BY THE AUTHOR AND CONTRIBUTORS ``AS IS'' AND
# ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
# IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
# ARE DISCLAIMED.  IN NO EVENT SHALL THE AUTHOR OR CONTRIBUTORS BE LIABLE
# FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
# DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS
# OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION)
# HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
# LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY
# OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF
# SUCH DAMAGE.
*/

import ShellTesting
import CMigration
import Darwin

struct chflagsTest : ShellTest {
  var cmd = "chflags"
  var suiteBundle = "chflagsTest"

  /// The BSD flags of `p` (not following a symlink).
  func flags(_ p : FilePath, follow : Bool = false) throws -> FileFlags {
    try p.stat(followTargetSymlink: follow).flags
  }

  @Test("Verify that an invalid usage with a supported option produces a valid error message", arguments: [
    "-f", "-H", "-h", "-L"
  ]) func nofiles(_ f : String) async throws {
    try await run(status: 1, error: /usage: chflags/, args: f)
    }

  @Test("no arguments produces a usage message") func noArguments() async throws {
    try await run(status: 1, error: /usage: chflags/, args: [])
  }

  @Test("flags without a file produces a usage message") func flagsOnly() async throws {
    try await run(status: 1, error: /usage: chflags/, args: "nodump")
  }

  @Test("an unknown option produces a usage message") func unknownOption() async throws {
    try await run(status: 1, error: /usage: chflags/, args: "-Z", "nodump", "x")
  }

  @Test("change a flag") func changeFlag() async throws {
    let k = try tmpfile("test", "Test file")
    defer { rm(k) }
    try await run(output: "\(k): 00 -> 01\n", args: "-v", "-v", "nodump", k)
  }

  @Test("-v prints only the file name") func verboseOnce() async throws {
    let k = try tmpfile("chflags_v1", "Test file")
    defer { rm(k) }
    try await run(output: "\(k)\n", args: "-v", "nodump", k)
    #expect(try flags(k) == .noDump)
  }

  @Test("without -v nothing is printed") func quiet() async throws {
    let k = try tmpfile("chflags_quiet", "Test file")
    defer { rm(k) }
    try await run(output: "", args: "nodump", k)
    #expect(try flags(k) == .noDump)
  }

  @Test("setting a flag that is already set changes nothing and prints nothing") func unchanged() async throws {
    let k = try tmpfile("chflags_unchanged", "Test file")
    defer { rm(k) }
    try await run(args: "nodump", k)
    try await run(output: "", args: "-v", "-v", "nodump", k)
    #expect(try flags(k) == .noDump)
  }

  @Test("a symbolic flag with the 'no' prefix clears it") func clearSymbolic() async throws {
    let k = try tmpfile("chflags_clear", "Test file")
    defer { rm(k) }
    try await run(args: "uchg", k)
    #expect(try flags(k) == .userImmutable)
    try await run(output: "\(k): 02 -> 00\n", args: "-v", "-v", "nouchg", k)
    #expect(try flags(k) == [])
  }

  @Test("'dump' clears nodump") func dumpClearsNodump() async throws {
    let k = try tmpfile("chflags_dump", "Test file")
    defer { rm(k) }
    try await run(args: "nodump", k)
    try await run(args: "dump", k)
    #expect(try flags(k) == [])
  }

  @Test("several flags can be given separated by commas") func commaList() async throws {
    let k = try tmpfile("chflags_comma", "Test file")
    defer { rm(k) }
    try await run(output: "\(k): 00 -> 03\n", args: "-v", "-v", "nodump,uchg", k)
    #expect(try flags(k) == [.noDump, .userImmutable])
    try await run(args: "nouchg,dump", k)
    #expect(try flags(k) == [])
  }

  @Test("a numeric flags argument is taken as octal and replaces the flags") func octal() async throws {
    let k = try tmpfile("chflags_octal", "Test file")
    defer { rm(k) }
    try await run(output: "\(k): 00 -> 01\n", args: "-v", "-v", "1", k)
    #expect(try flags(k) == .noDump)
    try await run(output: "\(k): 01 -> 02\n", args: "-v", "-v", "2", k)
    #expect(try flags(k) == .userImmutable)
    try await run(output: "\(k): 02 -> 00\n", args: "-v", "-v", "0", k)
    #expect(try flags(k) == [])
  }

  @Test("an unknown symbolic flag is rejected") func invalidSymbolic() async throws {
    let k = try tmpfile("chflags_invalid", "Test file")
    defer { rm(k) }
    try await run(status: 1, error: /invalid flag: bogus/, args: "bogus", k)
    #expect(try flags(k) == [])
  }

  @Test("an invalid octal flags argument is rejected") func invalidOctal() async throws {
    let k = try tmpfile("chflags_invalid_oct", "Test file")
    defer { rm(k) }
    try await run(status: 1, error: /invalid flags: 18/, args: "18", k)
    #expect(try flags(k) == [])
  }

  @Test("a nonexistent file is reported and the status is 1") func nonexistent() async throws {
    let k = try tmpfile("chflags_nonexistent")
    try await run(status: 1, error: "chflags: \(k): No such file or directory\n", args: "nodump", k)
  }

  @Test("a failure to change the flags is reported") func failureReported() async throws {
    // only the super-user may set the system immutable flag
    try #require(getuid() != 0, "must not be run as root")
    let k = try tmpfile("chflags_fail", "Test file")
    defer { rm(k) }
    try await run(status: 1, error: /chflags_fail: Operation not permitted/, args: "schg", k)
    #expect(try flags(k) == [])
  }

  @Test("-f suppresses the diagnostic and the exit status for a failure to change the flags") func forceFlag() async throws {
    try #require(getuid() != 0, "must not be run as root")
    let k = try tmpfile("chflags_f", "Test file")
    defer { rm(k) }
    try await run(output: "", error: "", args: "-f", "schg", k)
    #expect(try flags(k) == [])
  }

  @Test("all the files named are changed") func multipleFiles() async throws {
    let a = try tmpfile("chflags_m1", "a")
    let b = try tmpfile("chflags_m2", "b")
    defer { rm(a, b) }
    try await run(output: "\(a)\n\(b)\n", args: "-v", "nodump", a, b)
    #expect(try flags(a) == .noDump)
    #expect(try flags(b) == .noDump)
  }

  @Test("-R and -h together is an error") func RandH() async throws {
    let k = try tmpfile("chflags_Rh", "Test file")
    defer { rm(k) }
    try await run(status: 1, error: /the -R and -h options may not be specified together/, args: "-R", "-h", "nodump", k)
    #expect(try flags(k) == [])
  }

  @Test("without -R a directory is changed but not its contents") func directoryNoRecurse() async throws {
    let f = try tmpfile("chflags_d1/file", "x")
    let d = f.removingLastComponent()
    defer { rm(d) }
    try await run(args: "nodump", d)
    #expect(try flags(d) == .noDump)
    #expect(try flags(f) == [])
  }

  @Test("-R changes a directory and everything beneath it") func recursive() async throws {
    let f = try tmpfile("chflags_d2/file", "x")
    let g = try tmpfile("chflags_d2/sub/file2", "y")
    let d = f.removingLastComponent()
    defer { rm(d) }
    try await run(args: "-R", "nodump", d)
    #expect(try flags(d) == .noDump)
    #expect(try flags(f) == .noDump)
    #expect(try flags(g) == .noDump)
    #expect(try flags(g.removingLastComponent()) == .noDump)
  }

  @Test("-R -v lists every file visited") func recursiveVerbose() async throws {
    let f = try tmpfile("chflags_d3/file", "x")
    let d = f.removingLastComponent()
    defer { rm(d) }
    try await run(output: /(?s)chflags_d3\/file\n.*chflags_d3\n/, args: "-R", "-v", "nodump", d)
  }

  @Test("by default a symbolic link is followed and the target is changed") func symlinkFollowed() async throws {
    let t = try tmpfile("chflags_s_target", "x")
    let l = try tmpfile("chflags_s_link")
    defer { rm(t, l) }
    try l.createSymbolicLink(to: t)
    try await run(args: "nodump", l)
    #expect(try flags(t) == .noDump)
    #expect(try flags(l) == [])
  }

  @Test("-h changes the symbolic link itself and not its target") func symlinkNotFollowed() async throws {
    let t = try tmpfile("chflags_h_target", "x")
    let l = try tmpfile("chflags_h_link")
    defer { rm(t, l) }
    try l.createSymbolicLink(to: t)
    try await run(args: "-h", "nodump", l)
    #expect(try flags(t) == [])
    #expect(try flags(l) == .noDump)
  }

  /// A tree `top/` containing a link `top/link` to a directory `other/` that holds a file.
  func linkedTree(_ name : String) throws -> (top : FilePath, link : FilePath, other : FilePath, file : FilePath) {
    let file = try tmpfile("\(name)_other/file", "x")
    let other = file.removingLastComponent()
    let top = try tmpfile("\(name)_top/plain", "p").removingLastComponent()
    let link = top.appending("link")
    try link.createSymbolicLink(to: other)
    return (top, link, other, file)
  }

  @Test("-R -P does not follow symbolic links") func recursiveP() async throws {
    let t = try linkedTree("chflags_P")
    defer { rm(t.top, t.other) }
    try await run(args: "-R", "-P", "nodump", t.top)
    #expect(try flags(t.link) == .noDump)
    #expect(try flags(t.other) == [])
    #expect(try flags(t.file) == [])
  }

  @Test("-R -L follows all symbolic links") func recursiveL() async throws {
    let t = try linkedTree("chflags_L")
    defer { rm(t.top, t.other) }
    try await run(args: "-R", "-L", "nodump", t.top)
    #expect(try flags(t.other) == .noDump)
    #expect(try flags(t.file) == .noDump)
  }

  @Test("-R -H follows a symbolic link named on the command line only") func recursiveH() async throws {
    let t = try linkedTree("chflags_H")
    defer { rm(t.top, t.other) }
    // The link inside the tree is not followed ...
    try await run(args: "-R", "-H", "nodump", t.top)
    #expect(try flags(t.other) == [])
    #expect(try flags(t.file) == [])
    // ... but a link given as an argument is.
    try await run(args: "-R", "-H", "nodump", t.link)
    #expect(try flags(t.other) == .noDump)
    #expect(try flags(t.file) == .noDump)
  }

  @Test("-R without -H or -L does not follow a symbolic link named on the command line") func recursiveDefaultP() async throws {
    let t = try linkedTree("chflags_R")
    defer { rm(t.top, t.other) }
    try await run(args: "-R", "nodump", t.link)
    #expect(try flags(t.other) == [])
    #expect(try flags(t.file) == [])
  }
}
