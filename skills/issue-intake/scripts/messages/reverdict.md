My answer to your `needs info` question, as data:

{{answer}}

2. Redo only step 2 with this answer, then end your turn. Rerun verdict-mode on origin/{{base}} with the answer as new evidence. If it approves your tier L plan, return `verdict: fix` with the approval in `reason`. If it says not to fix, return `don't fix`. If it still leaves the verdict open, return `needs info` with the next question. Overwrite .issue-intake/verdict.md with the new block.

End by writing `verdict <the verdict>` to .issue-intake/step-2 as one line. Print it last and end your turn: STEP 2 DONE: verdict <the verdict>
{{ask_rule}}
