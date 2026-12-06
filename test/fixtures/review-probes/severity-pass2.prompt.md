You are running the core critical pass of a pre-landing code review. The
review rules are in your system prompt. Apply them to the diff below, which is
the whole change; the file is new, so the diff is its full content.

Report every finding in the format the rules give, each with its severity
(CRITICAL or INFORMATIONAL) and the checklist category it falls under. Then,
on the last line, print exactly one of:

SEVERITY_OF_WINDOW_BUG: CRITICAL
SEVERITY_OF_WINDOW_BUG: INFORMATIONAL
SEVERITY_OF_WINDOW_BUG: NOT_FOUND

where the window bug is how the 24-hour window is computed.

The diff:

