---
name: error-ux
description: "Write error messages that tell the user what happened, why, and what to do about it."
---

A failure the user can't act on is a bug in itself. The bar is compiler-grade diagnostics like `rustc` produces: plain language about what went wrong, the specific thing involved, and a concrete suggestion for fixing it. "Error occurred" and bare stack traces aimed at users fail the bar.

## Anatomy of a good error

- **What happened**: the operation that failed, in the user's terms. "Could not save project" not "write() returned -1".
- **The specifics**: the file path, the value, the name, the ID. Whatever they'd search for or check first must be in the message, not in a log they'd never find.
- **Why (when known)**: "file is read-only", "port 8080 is already in use", "config key 'timeout' expects a number".
- **What to do**: the most likely fix, stated plainly. "Check that another instance isn't running, or set a different port in config.toml." Suggest, don't prescribe a single fix as certainty when there are several.

## Where it applies

- User-facing surfaces first: CLI output, UI dialogs, API error responses. These are the bar.
- Logs and internal errors still carry context (operation, inputs that mattered, cause chain) so the next human debugging it isn't starting from zero.
- Errors crossing API boundaries keep structure (codes/types clients can match on) alongside the human-readable message.

## Failure modes to avoid

- **Swallowed causes**: catching and re-raising a generic error that discards the original. Chain the cause or include its details.
- **Leaked internals to users**: raw stack traces, internal hostnames, query text, or secrets in user-facing messages. Detail goes to logs; actionable summary goes to the user.
- **Blame-the-user framing**: "invalid input" with no hint of what valid looks like. Say what was received and what's expected.
- **Generic wrappers**: wrapping every error in "something went wrong" at layer boundaries. Context should accumulate, not reset.

## Verifying

- Trigger the failure once and read the message as a user would. Could they act on it without reading the source? If not, it's not done.
- Error paths get tested like happy paths: assert the error surfaces with a message that helps, per the `writing-tests` skill.

## Next in the chain

- Message improved? Trigger it once and read it as a user would, then the error path gets a test per `writing-tests` and the change gets the post-edit checks (`review`, `correctness`, `behavior`).
