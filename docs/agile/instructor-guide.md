# Instructor guide

How to run this repository as a live Scrum classroom.

## Setup checklist

1. Create the GitHub repository under your **Simulation** org or user (suggested name: `Simulation-Student-Management-Scrum`).  
2. Install and authenticate GitHub CLI (`repo` + `project` scopes).  
3. Run `.\scripts\setup-github-project.ps1`.  
4. Invite students as collaborators.  
5. Assign Scrum accountabilities for the exercise:
   - Product Owner (can be instructor or rotating student)
   - Scrum Master (rotating student)
   - Developers (everyone else)

## Session A — Backlog refinement (20 minutes)

**Goal:** Make Sprint 1 stories Ready.

1. Open **Product Backlog** view (5 min) — walk Epics.  
2. Deep-dive Register / Log in / Validation (10 min) — clarify AC.  
3. Estimate with Planning Poker or fist-of-five (5 min).  
4. Label Ready items `sprint-ready` and set Status **Ready**.

**Coach tip:** Reject vague stories. Ask “How will QA know it works?”

## Session B — Sprint planning (20 minutes)

**Sprint Goal:** Users can create an account and log in successfully.  
**Capacity:** 20 points (use as a teaching limit).

1. Confirm Why → write Sprint Goal on the Project (3 min).  
2. Select Register, Log in, Basic account validation (7 min).  
3. Break into frontend / backend / database / testing tasks (7 min).  
4. Assign owners and Teams (3 min).  
5. Filter **Current Sprint** board to this iteration.

## Session C — Daily Scrum (2 minutes per student)

Stand in a circle (or call on each student):

- Toward the Sprint Goal?  
- Adapt today?  
- Blocked?

Instructor stays quiet unless process is broken (then coach as Scrum Master).

## Session D — Sprint Review (working demo)

1. Revisit Sprint Goal.  
2. Student demos register → validate → log in.  
3. Stakeholders (you / guests) give feedback.  
4. Capture new PBIs live on the backlog.

## Session E — Retrospective — Start / Stop / Continue (15–20 min)

1. Silent sticky notes (5 min).  
2. Group themes (5 min).  
3. Choose **one** Start and **one** Stop with owners (5–10 min).

## Controlled mid-Sprint change (required exercise)

### Scenario

> The Product Owner announces: **email verification is now required before a new user can log in.**

### Teaching moves

1. **Do not** immediately add it to In Progress.  
2. Facilitate a 10-minute discussion:
   - Does it support the Sprint Goal?
   - What is the impact on Register / Log in?
   - New acceptance criteria?
   - Dependencies (email provider, templates)?
   - Stay in Sprint or return to Product Backlog?
3. Likely healthy outcome for training: add an Epic/Story to the **Product Backlog**, keep Sprint Goal stable, optionally spike next Sprint.  
4. If the team insists it is Critical, renegotiate scope: what drops out of the Sprint?

### Learning outcome

Students practice negotiation and backlog ordering — not panic coding.

## Grading ideas (optional)

| Behavior | Evidence |
|----------|----------|
| Board hygiene | Status matches reality |
| PR quality | Template filled, linked issue |
| Collaboration | Reviews left on classmates’ PRs |
| Scrum understanding | Retro actions + change discussion notes |

## Common mistakes to correct

- Treating Story Points as hours  
- PO assigning tasks to individuals  
- Daily Scrum as instructor status meeting  
- Marking Done without tests/review  
- Comparing team velocity across classes as performance
