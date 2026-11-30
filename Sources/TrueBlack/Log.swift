import os

/// View with: log stream --predicate 'subsystem == "local.trueblack.app"' --info
let log = Logger(subsystem: "local.trueblack.app", category: "TrueBlack")
