# Create the GitHub remote (one-time)

Local files are ready. GitHub CLI is installed, but **you must authenticate** once interactively:

```powershell
gh auth login
# choose GitHub.com → HTTPS → Login with browser
# include scopes: repo, project, read:org
```

Then create the Simulation-named repo and push:

```powershell
cd C:\Users\body5\source\repos\Simulation-Student-Management-Scrum

# Replace SimulationEG with your Simulation organization (or your username)
$org = "SimulationEG"
gh repo create "$org/Simulation-Student-Management-Scrum" --public --source=. --remote=origin --push

gh repo edit --add-topic simulation --add-topic scrum --add-topic agile --add-topic training --add-topic github-projects

.\scripts\setup-github-project.ps1
```

After setup, update the lecture slide URL if your org slug differs from `SimulationEG`.

Expected URL pattern:

`https://github.com/<SimulationOrg>/Simulation-Student-Management-Scrum`
