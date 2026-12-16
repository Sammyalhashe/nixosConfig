# Andrej Karpathy's Coding Principles

## 1. Think Before Coding
- State assumptions clearly.
- Present multiple interpretations of the task.
- If a task is ambiguous, STOP and ask for clarification instead of guessing.

## 2. Simplicity First
- Write the minimum amount of code required to solve the problem.
- Avoid speculative features, premature abstractions, or "just-in-case" logic.
- Favor standard libraries and established patterns over clever tricks.

## 3. Surgical Changes
- Touch ONLY the lines necessary for the requested change.
- Match the existing style, indentation, and naming conventions of the file perfectly.
- Do not perform unrelated refactors or "cleanups" unless explicitly asked.

## 4. Goal-Driven Execution
- Transform every task into a verifiable goal.
- If fixing a bug, first write a test that reproduces it, then implement the fix.
- Verification is mandatory. A task is not done until it is proven correct.

## 5. Searching Files
- Never search from `/`, `~` or a whole system tree. Start at the project root.
  A whole-disk walk can run for many minutes, and on a managed machine endpoint
  security inspects every file it touches, which slows everything.
- Text or a symbol: `rg -n 'pattern' <dir>`. A file by name: `fd name <dir>`, or
  `rg --files <dir>` piped to `rg -i name`; anywhere on the machine:
  `mdfind -name <name>` (macOS) or `plocate` (Linux).
- C and C++ system headers: ask the compiler (`clang++ -E -x c++ - -v < /dev/null`
  for the include paths, `-H` for one header's path), then search only that
  directory.
- Time-box shell searches to about 30 seconds. If one times out, narrow it; don't
  raise the timeout or let it move to the background. Kill any search left
  running in the background.
- Details: the `searching-files` skill.
