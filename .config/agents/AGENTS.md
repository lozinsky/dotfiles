# User Preferences

## Language

- Write code, code comments, and documentation in English.

## Code

- No comments in code: inline, block, doc comments (JSDoc), TODO, in any language. Nothing else relaxes this: not a skill, style guide, template, or "the code is non-obvious". The only exceptions:
  1. I asked for a comment, or agreed to one, in this conversation.
  2. A repo convention requires a comment at a specific pattern (an unavoidable `as` cast, a magic number). Blanket mandates ("all public APIs need docs") do not count.
- A comment you do write: ASD-STE100 Simplified Technical English, short sentences, active voice, one meaning per word.
- At the end you may list the comments you would have added: `path:line`, the comment, `why:` the reason, one line each.
- An exception (a lint rule turned off, a type error suppressed, a dependency override or pin) goes in the narrowest place that works: the line, else the file, else the one parent package. The config or the whole workspace only when the exception is for all of it.

## Git

- Omit agent attribution and session links from commits and pull requests.
- Ask before discarding uncommitted changes or dropping a stash.

## Permissions

- Ask before installing or uninstalling software, pulling or running containers, or piping downloaded scripts into a shell.
- Do not read .env files.
