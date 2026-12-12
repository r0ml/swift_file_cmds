// Copyright (c) 1868 Charles Babbage
// Modernized by Robert "r0ml" Lefkowitz <code@liberally.net> in 2026

import CMigration
import libxo

/// Lets libxo take its own arguments (such as `--libxo=json`) from the command line.
///
/// - Parameter arguments: The whole command line, the program's name first.
/// - Returns: The arguments that are left, without the program's name; `nil` if libxo found a problem.
func xo_parse_args(_ arguments : [String]) -> [String]? {
  var argv : [UnsafeMutablePointer<CChar>?] = arguments.map { strdup($0) } + [nil]
  // libxo keeps pointing at the program's name, so the copies of the arguments are not freed
  let n = Int(argv.withUnsafeMutableBufferPointer { libxo.xo_parse_args(Int32(arguments.count), $0.baseAddress) })
  if n < 0 { return nil }
  return argv.prefix(n).dropFirst().compactMap { $0.map { String(cString: $0) } }
}

@discardableResult func xo_attr(_ name : String, _ value : String) -> xo_ssize_t {
  value.withCString { v in
    withVaList([v]) { xo_attr_hv(nil, name, "%s", $0) }
  }
}

/// Warns, as `warn` does, with the description of `code`.
func xo_warnc(_ code : Int32, _ message : String) {
  message.withCString { m in
    withVaList([m]) { xo_warn_hcv(nil, code, 0, "%s", $0) }
  }
}

/// Warns, as `warnx` does.
func xo_warnx(_ message : String) {
  message.withCString { m in
    withVaList([m]) { xo_warn_hcv(nil, -1, 0, "%s", $0) }
  }
}

/// Warns and ends the program, as `errx` does.
func xo_errx(_ eval : Int32, _ message : String) -> Never {
  xo_warnx(message)
  xo_finish()
  exit(Int(eval))
}

/// Ends the program after a failure writing the output.
func xo_err(_ code : Int32, _ message : String) -> Never {
  xo_warnc(code, message)
  xo_finish()
  exit(1)
}

/// Emits what the format says, with the values it asks for; strings are given to libxo as C strings.
@discardableResult func xo_emit(_ fmt : String, _ values : Any...) -> Int {
  func go(_ i : Int, _ collected : [CVarArg]) -> Int {
    if i == values.count {
      return withVaList(collected) { Int(xo_emit_hv(nil, fmt, $0)) }
    }
    if let s = values[i] as? String {
      return s.withCString { go(i + 1, collected + [$0]) }
    }
    guard let v = values[i] as? CVarArg else { fatalError("xo_emit: can't pass \(values[i])") }
    return go(i + 1, collected + [v])
  }
  return go(0, [])
}
