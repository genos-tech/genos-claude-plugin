# Task body

Keep a task description under about 150 words. Details that keep growing belong in a note linked
from the task.

## Feature or chore

```
### 🧾 Request
What was asked, in the person's own words (quote them), and why now.

### ✅ Acceptance criteria
- Observable result 1
- Observable result 2

### 🛠️ Approach
How it will be done, in one to three lines. What is left out.
```

## Bug

```
### 🐞 Summary
What the person reported, in their words.

### 🔁 Steps to reproduce

### 🎯 Expected behavior

### 💥 Actual behavior
```

Never leave a part out, also in a sub-task or a small bug. Not known yet: write "to decide". Expected behavior is a
bug's acceptance criteria; add the approach once the cause is known.

## When finished work is sent back

Reopen the task (status with a reason), fix its title if it is no longer true, and append to its body:

```
### 🔁 Sent back 2026-03-04
> the person's words

- Done now means: new observable result
- Approach now: how it will be done, in one to three lines
```

A new task also gets a parent that will outlive it, and what blocks it and what it blocks.
