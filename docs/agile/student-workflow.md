# Student workflow

You are a **Developer** on the Simulation Scrum Team (programmers, testers, designers — all “Developers” in Scrum).

## 1. Find work

1. Open the GitHub Project **Student Management System - Scrum Training**  
2. Use **Current Sprint** (board) or **Product Backlog** (table)  
3. Pick a **Ready** User Story or Task with your Team label  
4. Assign yourself  

## 2. Before coding

- Read acceptance criteria  
- Confirm Definition of Ready  
- Break remaining work into Tasks if needed  
- Set Status → **In Progress**  

## 3. Implementation branch

```powershell
git checkout main
git pull
git checkout -b feature/issue-12-register-account
```

Use the issue number in the branch name.

## 4. Pull Request

1. Push your branch  
2. Open a PR using the template  
3. Link with `Closes #12`  
4. Move card → **In Review**  
5. Request review  

## 5. After approval

1. Merge (squash preferred)  
2. Move card → **Testing** then **Done** when DoD is met  
3. Delete the branch  

## 6. Blocked?

- Add label `blocked`  
- Write what you tried in the issue comment  
- Raise it in the Daily Scrum  

## Do not

- Start coding Critical work that is not in the Sprint without discussion  
- Mark work Done without DoD  
- Skip linking PRs to issues  
