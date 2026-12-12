// Modernized by Robert M. Lefkowitz <r0ml@liberally.net> in 2025 using an LLM
// from a file containing the following notice:

/*
 Copyright 2014, Google Inc. All rights reserved.

 Redistribution and use in source and binary forms, with or without
 modification, are permitted provided that the following conditions are
 met:

 * Redistributions of source code must retain the above copyright
   notice, this list of conditions and the following disclaimer.
 * Redistributions in binary form must reproduce the above copyright
   notice, this list of conditions and the following disclaimer in the
   documentation and/or other materials provided with the distribution.
 * Neither the name of Google Inc. nor the names of its
   contributors may be used to endorse or promote products derived from
   this software without specific written permission.

 THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
 "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
 LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
 A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
 OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
 SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
 LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
 DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
 THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
 (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
 OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
*/

import ShellTesting

struct truncateTest : ShellTest {
  var cmd = "truncate"
  var suiteBundle = "file_cmds_truncateTest"

  func assertFileNotExists(_ path: FilePath, file: StaticString = #file, line: UInt = #line) {
    #expect(!path.exists, "File \(path.string) should not exist")
  }

  @Test("Verify that truncate exits >0 when passed an invalid command line option") func illegal_option() async throws {
    let k = try tmpfile("output3.txt")
    rm(k)
    defer { rm(k) }
    try await run(status: 1, error: /truncate: illegal option -- 7/, args: ["-7", "-s0", k] )
    assertFileNotExists(k)
  }


  @Test("Verifies that truncate exits >0 when passed an invalid power of two convention") func illegal_size() async throws {
    let k = try tmpfile("output4.txt")
    defer { rm(k) }
    try await run(status: 1, error: /truncate: invalid size argument `\+1L'/, args: ["-s+1L", k] )
    assertFileNotExists(k)
  }


  @Test("Verifies that truncate exits >0 when passed a size that is INT64_MAX < size <= UINT64_MAX") func too_large_size() async throws {
    let k = try tmpfile("output5.txt")
    defer { rm(k) }
    try await run(status: 1, error: /truncate: invalid size argument \`8388608t'/, args: ["-s8388608t", k] )
    assertFileNotExists(k)
  }

  @Test("Verifies that -c prevents creation of new files") func opt_c() async throws {
    try await run(status: 0, args: ["-c", "-s", "0", "doesnotexist.txt"] )
    assertFileNotExists("doesnotexist.txt")
    let k = try tmpfile("reference", "")
    defer { rm(k) }
    try await run(args: ["-c", "-r", k, "doesnotexist.txt"] )
    assertFileNotExists("doesnotexist.txt")
    let k2 = try tmpfile("exists.txt", "")
    defer { rm(k2) }
    try await run(args: ["-c", "-s1", k2] )
    let j = try k2.readAllBytes()
    #expect(j.count == 1)
  }

  @Test("Verifies that truncate command line flags -s and -r cannot be specified together") func opt_rs() async throws {
    let k = try tmpfile("afile")
    defer { rm(k) }
    try await run(status: 1, error: /usage: truncate/, args: ["-s0", "-r", k, k])
  }


  @Test("Verifies that truncate needs a list of files on the command line") func no_files() async throws {
    try await run(status: 1, error: /usage: truncate/, args: ["-s1"])
  }

  @Test("Verifies that truncate detects a non-existent reference file") func bad_refer() async throws {
    let k = try tmpfile("afile")
    defer { rm(k) }
    rm(k)
    try await run(status: 1, error: /truncate: .*afile: No such file or directory/, args: ["-r", k, k])
  }

  @Test("Verifies that truncate reports an error during truncation") func bad_truncate() async throws {
    let k = try tmpfile("exists.txt", "")
    defer { rm(k) }
    try k.setPermissions(FilePermissions(rawValue: 0o444))
    try await run(status: 1, error: /truncate: .*exists.txt: Permission denied/, args: ["-s1", k])
  }

  @Test("Verifies truncate can make and grow a new 1m file") func new_absolute_grow() async throws {
    let k = try tmpfile("output.txt")
    defer { rm(k) }
    try await run(args: ["-s1k", k])
    let j = try k.readAsString()
    #expect(j.count == 1024, "expected file size of 1k")
    try await run(args: ["-s1M", k])
    // let jj = try k.readAsString()
    let jc = try k.stat(followTargetSymlink: true).size
    #expect(jc == 1048576, "expected file size of 1M")
  }

  @Test("Verifies that truncate can make and shrink a new 1m file") func new_absolute_shrin() async throws {
    let k = try tmpfile("output2.txt")
    defer { rm(k) }
    try await run(args: ["-s1M", k])
    let jc = try k.stat(followTargetSymlink: true).size
    #expect(jc == 1048576, "expected file size of 1M")
    try await run(args: ["-s1k", k])
    let jk = try k.stat(followTargetSymlink: true).size
    #expect(jk == 1024, "expected file size of 1k")
  }

  @Test("Verifies truncate can make and grow a new 1m file using relative sizes") func new_relative_grow() async throws {
    let k = try tmpfile("output7.txt")
    defer { rm(k) }
    try await run(args: ["-s+1k", k])
    let jk = try k.stat(followTargetSymlink: true).size
    #expect(jk == 1024, "expected file size of 1k")
    try await run(args: ["-s+1047552", k])
    let jc = try k.stat(followTargetSymlink: true).size
    #expect(jc == 1048576, "expected file size of 1m")
  }

  @Test("Verifies truncate can make and shrink a new 1m file using relative sizes") func new_relative_shrink() async throws {
    let k = try tmpfile("output8.txt")
    defer { rm(k) }
    try await run(args: ["-s+1049600", k])
    let jk = try k.stat(followTargetSymlink: true).size
    #expect(jk == 1049600, "expected file size of 1m")
    try await run(args: ["-s-1M", k])
    let jc = try k.stat(followTargetSymlink: true).size
    #expect(jc == 1024, "expected file size of 1k")
  }

  @Test("Verifies truncate handles open failures correctly in a list of files") func cannot_open() async throws {
    let before = try tmpfile("before", "")
    let z = try tmpfile("0000", "")
    let after = try tmpfile("after", "")
    defer { rm(before, z, after) }
    try z.setPermissions(FilePermissions(rawValue: 0))

    try await run(status: 1, args: ["-c", "-s1k", before, z, after])
    let jc = try before.stat(followTargetSymlink: true).size
    #expect(jc == 1024, "expected file size of 1k")
    let jd = try after.stat(followTargetSymlink: true).size
    #expect(jd == 1024, "expected file size of 1k")
    let je = try z.stat(followTargetSymlink: true).size
    #expect(je == 0, "expected file size of zero")
  }

  @Test("Verifies that truncate can use a reference file") func reference() async throws {
    let k = try tmpfile("reference2", "123\n")
    let j = try tmpfile("afile2")
    defer { rm(j, k) }
    try await run(args: ["-r", k, j])
    let jc = try j.stat(followTargetSymlink: true).size
    #expect(jc == 4, "new file should also be 4 bytes")
  }

  @Test("Verifies truncate can make and grow zero byte file") func new_zero() async throws {
    let k = try tmpfile("output9.txt")
    defer { rm(k) }
    try await run(args: ["-s0", k])
    let jc = try k.stat(followTargetSymlink: true).size
    #expect(jc == 0, "expected file size of zero")
    try await run(args: ["-s+0", k])
    let jd = try k.stat(followTargetSymlink: true).size
    #expect(jd == 0, "expected file size of zero")
  }

  @Test("Verifies truncate treats negative sizes as zero") func negative() async throws {
    let k = try tmpfile("afile3.txt", "abcd\n")
    defer { rm(k) }
    try await run(args: ["-s-100", k])
    let jc = try k.stat(followTargetSymlink: true).size
    #expect(jc == 0, "new file should now be zero bytes")
  }

  @Test("Verifies truncate round up") func roundup() async throws {
    let k = try tmpfile("afile4.txt", "abcd\n")
    defer { rm(k) }
    try await run(args: ["-s%100", k])
    let jc = try k.stat(followTargetSymlink: true).size
    #expect(jc == 100, "new file should now be 100 bytes")
  }

  @Test("Verifies truncate round down") func rounddown() async throws {
    let k = try tmpfile("afile5.txt", "abcd\n")
    defer { rm(k) }
    try await run(args: ["-s/2", k])
    let jc = try k.stat(followTargetSymlink: true).size
    #expect(jc == 4, "new file should now be 4 bytes")
  }

  @Test("Verifies truncate round down to zero") func rounddown_zero() async throws {
    let k = try tmpfile("afile6.txt", "abcd\n")
    defer { rm(k) }
    try await run(args: ["-s/10", k])
    let jc = try k.stat(followTargetSymlink: true).size
    #expect(jc == 0, "new file should now be 0 bytes")
  }
}

