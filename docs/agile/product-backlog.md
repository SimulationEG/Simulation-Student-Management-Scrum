# Product backlog (seed)

Ordered list used for training. Issues are created by `scripts/setup-github-project.ps1`.

> The Product Backlog is **ordered and evolving** — not a fixed contract.

---

## Epic 1 — User Management

**Business objective:** Let people access the system safely.  
**Problem:** Without accounts, nothing else can be secured.  
**Expected value:** Authenticated users with basic profile control.

| Priority | Story | Points (suggested) | Sprint 1 |
|----------|-------|--------------------|----------|
| Critical | Register a new account | 5 | Yes |
| Critical | Log in | 5 | Yes |
| High | Basic account validation | 3 | Yes |
| Medium | Log out | 2 | Later |
| Medium | Reset password | 8 | Later |
| Medium | Manage user profile | 5 | Later |

---

## Epic 2 — Student Management

**Business objective:** Maintain accurate student records.  
**Problem:** Student data is fragmented.  
**Expected value:** CRUD + search for students.

| Priority | Story | Points (suggested) |
|----------|-------|--------------------|
| High | Add a student | 5 |
| High | Edit a student | 5 |
| High | View student details | 3 |
| Medium | Search students | 5 |
| Medium | Delete a student | 3 |

---

## Epic 3 — Course Management

**Business objective:** Maintain the course catalog.  
**Problem:** Course information is outdated or incomplete.  
**Expected value:** Courses with instructors and archive support.

| Priority | Story | Points (suggested) |
|----------|-------|--------------------|
| High | Add a course | 5 |
| High | Edit a course | 3 |
| Medium | Assign an instructor | 5 |
| Medium | View course details | 3 |
| Low | Archive a course | 3 |

---

## Epic 4 — Enrollment

**Business objective:** Connect students to courses.  
**Problem:** Enrollment is tracked manually.  
**Expected value:** Enroll / cancel / list views.

| Priority | Story | Points (suggested) |
|----------|-------|--------------------|
| High | Enroll a student in a course | 8 |
| Medium | Cancel enrollment | 3 |
| Medium | View student enrollments | 3 |
| Medium | View course students | 3 |

---

## Epic 5 — Reporting

**Business objective:** Give managers visibility.  
**Problem:** Statistics require manual spreadsheets.  
**Expected value:** Simple stats + export.

| Priority | Story | Points (suggested) |
|----------|-------|--------------------|
| Medium | View student statistics | 5 |
| Medium | View course enrollment statistics | 5 |
| Low | Export student data | 8 |

---

## Sprint 1 selection

**Sprint Goal:** Users can create an account and log in successfully.  
**Capacity:** 20 story points.  
**Forecast:** Register (5) + Log in (5) + Basic account validation (3) = **13** (+ task overhead inside stories; leave buffer under 20).

See [sprint-1-seed.json](../../backlog/sprint-1-seed.json) for tasks and acceptance criteria.
