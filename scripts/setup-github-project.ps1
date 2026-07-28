<#
.SYNOPSIS
  Creates GitHub labels, issues, and a Projects v2 board for Scrum training.

.DESCRIPTION
  Idempotent setup for "Student Management System - Scrum Training".
  Safe to re-run: skips existing labels, issues (by title), project fields, and project items.

.NOTES
  Requires GitHub CLI (gh) authenticated with scopes: repo, project
  (and read:org when the project belongs to an organization).
#>

[CmdletBinding()]
param(
    [ValidateSet("User", "Organization")]
    [string]$OwnerType = "",

    [string]$OwnerLogin = "",

    [string]$ProjectTitle = "Student Management System - Scrum Training",

    [string]$SeedPath = ""
)

$ErrorActionPreference = "Stop"

function Write-Info($Message)  { Write-Host "[INFO]  $Message" -ForegroundColor Cyan }
function Write-Ok($Message)    { Write-Host "[OK]    $Message" -ForegroundColor Green }
function Write-Warn($Message)  { Write-Host "[WARN]  $Message" -ForegroundColor Yellow }
function Write-Err($Message)   { Write-Host "[ERROR] $Message" -ForegroundColor Red }

function Assert-Gh {
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
        Write-Err "GitHub CLI (gh) is not installed or not on PATH."
        Write-Host "Install: https://cli.github.com/  then run: gh auth login"
        exit 1
    }
    Write-Ok "GitHub CLI found: $(gh --version | Select-Object -First 1)"
}

function Assert-Auth {
    try {
        gh auth status 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "not authenticated" }
    }
    catch {
        Write-Err "You are not authenticated. Run: gh auth login"
        Write-Host "Required scopes: repo, project  (+ read:org for organization projects)"
        exit 1
    }
    Write-Ok "GitHub authentication looks good."
}

function Get-RepoContext {
    $raw = gh repo view --json nameWithOwner,name,owner 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Err "Could not detect repository. Run this script from a git repo with an origin remote."
        Write-Host $raw
        exit 1
    }
    $info = $raw | ConvertFrom-Json
    [PSCustomObject]@{
        NameWithOwner = $info.nameWithOwner
        Name          = $info.name
        OwnerLogin    = $info.owner.login
    }
}

function Invoke-GraphQl {
    param(
        [Parameter(Mandatory = $true)][string]$Query,
        [hashtable]$Variables = @{}
    )
    $payload = @{ query = $Query; variables = $Variables } | ConvertTo-Json -Depth 20 -Compress
    $tmp = [System.IO.Path]::GetTempFileName()
    # UTF-8 without BOM — BOM breaks gh api graphql --input
    [System.IO.File]::WriteAllText($tmp, $payload, [System.Text.UTF8Encoding]::new($false))
    try {
        $result = gh api graphql --input $tmp 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "GraphQL failed: $result"
        }
        $json = $result | ConvertFrom-Json
        if ($json.errors) {
            $msg = ($json.errors | ForEach-Object { $_.message }) -join "; "
            throw "GraphQL errors: $msg"
        }
        return $json.data
    }
    finally {
        Remove-Item $tmp -ErrorAction SilentlyContinue
    }
}

function Get-OwnerNodeId {
    param([string]$Login, [string]$Type)
    if ($Type -eq "Organization") {
        $data = Invoke-GraphQl -Query 'query($login:String!){ organization(login:$login){ id } }' -Variables @{ login = $Login }
        if (-not $data.organization) { throw "Organization '$Login' not found or not accessible." }
        return $data.organization.id
    }
    $data = Invoke-GraphQl -Query 'query($login:String!){ user(login:$login){ id } }' -Variables @{ login = $Login }
    if (-not $data.user) { throw "User '$Login' not found." }
    return $data.user.id
}

function Get-Project {
    param([string]$Login, [string]$Type, [string]$Title)
    if ($Type -eq "Organization") {
        $q = 'query($login:String!,$n:Int!){ organization(login:$login){ projectsV2(first:$n){ nodes{ id title number url } } } }'
        $data = Invoke-GraphQl -Query $q -Variables @{ login = $Login; n = 50 }
        return @($data.organization.projectsV2.nodes | Where-Object { $_.title -eq $Title })
    }
    $q = 'query($login:String!,$n:Int!){ user(login:$login){ projectsV2(first:$n){ nodes{ id title number url } } } }'
    $data = Invoke-GraphQl -Query $q -Variables @{ login = $Login; n = 50 }
    return @($data.user.projectsV2.nodes | Where-Object { $_.title -eq $Title })
}

function New-Project {
    param([string]$OwnerId, [string]$Title)
    $m = 'mutation($ownerId:ID!,$title:String!){ createProjectV2(input:{ownerId:$ownerId,title:$title}){ projectV2{ id title number url } } }'
    $data = Invoke-GraphQl -Query $m -Variables @{ ownerId = $OwnerId; title = $Title }
    return $data.createProjectV2.projectV2
}

function Get-ProjectFields {
    param([string]$ProjectId)
    $q = @'
query($id:ID!){
  node(id:$id){
    ... on ProjectV2 {
      fields(first:50){
        nodes{
          __typename
          ... on ProjectV2FieldCommon { id name }
          ... on ProjectV2SingleSelectField { id name options { id name } }
          ... on ProjectV2IterationField {
            id name
            configuration { iterations { id title startDate duration } }
          }
        }
      }
    }
  }
}
'@
    $data = Invoke-GraphQl -Query $q -Variables @{ id = $ProjectId }
    return @($data.node.fields.nodes)
}

function Ensure-SingleSelectField {
    param(
        [string]$ProjectId,
        [string]$FieldName,
        [string[]]$Options,
        $ExistingFields
    )
    $existing = $ExistingFields | Where-Object { $_.name -eq $FieldName } | Select-Object -First 1
    if ($existing) {
        Write-Ok "Field exists: $FieldName"
        return $existing
    }
    Write-Info "Creating field: $FieldName"
    $colors = @("BLUE", "GREEN", "YELLOW", "ORANGE", "RED", "PURPLE", "GRAY", "PINK")
    $optPayload = @()
    for ($i = 0; $i -lt $Options.Count; $i++) {
        $optPayload += @{
            name        = $Options[$i]
            color       = $colors[$i % $colors.Count]
            description = $Options[$i]
        }
    }
    $m = 'mutation($projectId:ID!,$name:String!,$options:[ProjectV2SingleSelectFieldOptionInput!]!){ createProjectV2Field(input:{projectId:$projectId,dataType:SINGLE_SELECT,name:$name,singleSelectOptions:$options}){ projectV2Field{ ... on ProjectV2SingleSelectField{ id name options{ id name } } } } }'
    $data = Invoke-GraphQl -Query $m -Variables @{ projectId = $ProjectId; name = $FieldName; options = $optPayload }
    return $data.createProjectV2Field.projectV2Field
}

function Ensure-TextField {
    param([string]$ProjectId, [string]$FieldName, $ExistingFields)
    $existing = $ExistingFields | Where-Object { $_.name -eq $FieldName } | Select-Object -First 1
    if ($existing) {
        Write-Ok "Field exists: $FieldName"
        return $existing
    }
    Write-Info "Creating text field: $FieldName"
    $m = 'mutation($projectId:ID!,$name:String!){ createProjectV2Field(input:{projectId:$projectId,dataType:TEXT,name:$name}){ projectV2Field{ ... on ProjectV2Field{ id name } } } }'
    $data = Invoke-GraphQl -Query $m -Variables @{ projectId = $ProjectId; name = $FieldName }
    return $data.createProjectV2Field.projectV2Field
}

function Ensure-IterationField {
    param([string]$ProjectId, [string]$FieldName, $ExistingFields)
    $existing = $ExistingFields | Where-Object { $_.name -eq $FieldName } | Select-Object -First 1
    if ($existing) {
        Write-Ok "Field exists: $FieldName"
        return $existing
    }
    Write-Info "Creating iteration field: $FieldName (1-week iterations)"
    $start = (Get-Date).Date.ToString("yyyy-MM-dd")
    $m = @'
mutation($projectId:ID!,$name:String!,$start:Date!,$duration:Int!,$count:Int!){
  createProjectV2Field(input:{
    projectId:$projectId,
    dataType:ITERATION,
    name:$name,
    iterationConfiguration:{ startDate:$start, duration:$duration, iterations:[{ title:"Sprint 1", startDate:$start, duration:$duration }] }
  }){
    projectV2Field{
      ... on ProjectV2IterationField{
        id name
        configuration{ iterations{ id title startDate duration } }
      }
    }
  }
}
'@
    # Note: iterationConfiguration shape can vary by API version; fallback below.
    try {
        $data = Invoke-GraphQl -Query $m -Variables @{
            projectId = $ProjectId
            name      = $FieldName
            start     = $start
            duration  = 7
            count     = 1
        }
        return $data.createProjectV2Field.projectV2Field
    }
    catch {
        Write-Warn "Iteration field auto-create failed ($($_.Exception.Message))."
        Write-Warn "Create field '$FieldName' manually in the Project UI (Settings → Fields → Iteration, 1 week), then re-run."
        return $null
    }
}

function Ensure-Label {
    param([string]$Name, [string]$Color, [string]$Description)
    $list = gh label list --json name --limit 200 | ConvertFrom-Json
    if ($list.name -contains $Name) {
        Write-Ok "Label exists: $Name"
        return
    }
    Write-Info "Creating label: $Name"
    gh label create $Name --color $Color --description $Description | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Failed creating label $Name" }
    Write-Ok "Created label: $Name"
}

function Get-ExistingIssueTitles {
    $issues = gh issue list --state all --limit 500 --json title | ConvertFrom-Json
    return @($issues | ForEach-Object { $_.title })
}

function New-IssueIfMissing {
    param(
        [string]$Title,
        [string]$Body,
        [string[]]$Labels,
        [string[]]$ExistingTitles
    )
    if ($ExistingTitles -contains $Title) {
        Write-Ok "Issue exists: $Title"
        $found = gh issue list --state all --limit 500 --json number,title | ConvertFrom-Json |
            Where-Object { $_.title -eq $Title } | Select-Object -First 1
        return $found.number
    }
    Write-Info "Creating issue: $Title"
    $labelArgs = @()
    foreach ($l in $Labels) { $labelArgs += @("--label", $l) }
    $bodyFile = [System.IO.Path]::GetTempFileName()
    Set-Content -Path $bodyFile -Value $Body -Encoding utf8
    try {
        $url = gh issue create --title $Title --body-file $bodyFile @labelArgs
        if ($LASTEXITCODE -ne 0) { throw "gh issue create failed for $Title" }
        if ($url -match '/issues/(\d+)') { return [int]$Matches[1] }
        throw "Could not parse issue number from: $url"
    }
    finally {
        Remove-Item $bodyFile -ErrorAction SilentlyContinue
    }
}

function Get-IssueNodeId {
    param([int]$Number, [string]$Owner, [string]$Repo)
    $q = 'query($o:String!,$r:String!,$n:Int!){ repository(owner:$o,name:$r){ issue(number:$n){ id } } }'
    $data = Invoke-GraphQl -Query $q -Variables @{ o = $Owner; r = $Repo; n = $Number }
    return $data.repository.issue.id
}

function Add-IssueToProject {
    param([string]$ProjectId, [string]$ContentId)
    $m = 'mutation($projectId:ID!,$contentId:ID!){ addProjectV2ItemById(input:{projectId:$projectId,contentId:$contentId}){ item{ id } } }'
    try {
        $data = Invoke-GraphQl -Query $m -Variables @{ projectId = $ProjectId; contentId = $ContentId }
        return $data.addProjectV2ItemById.item.id
    }
    catch {
        if ($_.Exception.Message -match 'already exists|duplicate') {
            Write-Warn "Project item already linked."
            return $null
        }
        # Re-query items for this content
        Write-Warn "addProjectV2ItemById: $($_.Exception.Message)"
        return $null
    }
}

function Set-SingleSelect {
    param([string]$ProjectId, [string]$ItemId, [string]$FieldId, [string]$OptionId)
    if (-not $ItemId -or -not $FieldId -or -not $OptionId) { return }
    $m = 'mutation($projectId:ID!,$itemId:ID!,$fieldId:ID!,$optionId:String!){ updateProjectV2ItemFieldValue(input:{projectId:$projectId,itemId:$itemId,fieldId:$fieldId,value:{singleSelectOptionId:$optionId}}){ projectV2Item{ id } } }'
    Invoke-GraphQl -Query $m -Variables @{
        projectId = $ProjectId
        itemId    = $ItemId
        fieldId   = $FieldId
        optionId  = $OptionId
    } | Out-Null
}

function Set-TextFieldValue {
    param([string]$ProjectId, [string]$ItemId, [string]$FieldId, [string]$Text)
    if (-not $ItemId -or -not $FieldId) { return }
    $m = 'mutation($projectId:ID!,$itemId:ID!,$fieldId:ID!,$text:String!){ updateProjectV2ItemFieldValue(input:{projectId:$projectId,itemId:$itemId,fieldId:$fieldId,value:{text:$text}}){ projectV2Item{ id } } }'
    Invoke-GraphQl -Query $m -Variables @{
        projectId = $ProjectId
        itemId    = $ItemId
        fieldId   = $FieldId
        text      = $Text
    } | Out-Null
}

function Get-OptionId($Field, [string]$Name) {
    if (-not $Field) { return $null }
    $opt = @($Field.options) | Where-Object { $_.name -eq $Name } | Select-Object -First 1
    return $opt.id
}

function Find-ItemIdForIssue {
    param([string]$ProjectId, [string]$IssueNodeId)
    $q = @'
query($id:ID!){
  node(id:$id){
    ... on ProjectV2 {
      items(first:100){
        nodes{
          id
          content{ ... on Issue { id } }
        }
      }
    }
  }
}
'@
    $data = Invoke-GraphQl -Query $q -Variables @{ id = $ProjectId }
    $node = @($data.node.items.nodes) | Where-Object { $_.content.id -eq $IssueNodeId } | Select-Object -First 1
    return $node.id
}

# -------------------- main --------------------

Write-Host ""
Write-Host "=== Simulation Scrum Training - GitHub Project Setup ===" -ForegroundColor White
Write-Host ""

Assert-Gh
Assert-Auth

$repo = Get-RepoContext
Write-Ok "Repository: $($repo.NameWithOwner)"

if (-not $OwnerType) {
    $choice = Read-Host "Project owner type? Enter User or Organization [User]"
    if ([string]::IsNullOrWhiteSpace($choice)) { $choice = "User" }
    $OwnerType = $choice
}
if ($OwnerType -notin @("User", "Organization")) {
    Write-Err "OwnerType must be User or Organization"
    exit 1
}

if (-not $OwnerLogin) {
    $defaultOwner = $repo.OwnerLogin
    $OwnerLogin = Read-Host "Owner login for the Project [$defaultOwner]"
    if ([string]::IsNullOrWhiteSpace($OwnerLogin)) { $OwnerLogin = $defaultOwner }
}

if (-not $SeedPath) {
    $SeedPath = Join-Path $PSScriptRoot "..\backlog\sprint-1-seed.json"
}
$SeedPath = (Resolve-Path $SeedPath).Path
$seed = Get-Content $SeedPath -Raw -Encoding utf8 | ConvertFrom-Json
Write-Ok "Loaded seed: $SeedPath"

# Labels
Write-Info "Ensuring labels..."
foreach ($l in $seed.labels) {
    Ensure-Label -Name $l.name -Color $l.color -Description $l.description
}

# Project
$ownerId = Get-OwnerNodeId -Login $OwnerLogin -Type $OwnerType
$existingProjects = @(Get-Project -Login $OwnerLogin -Type $OwnerType -Title $ProjectTitle)
if ($existingProjects.Count -gt 0) {
    $project = $existingProjects[0]
    Write-Ok "Project exists: $($project.url)"
}
else {
    Write-Info "Creating project '$ProjectTitle'..."
    $project = New-Project -OwnerId $ownerId -Title $ProjectTitle
    Write-Ok "Created project: $($project.url)"
}
$projectId = $project.id

# Link repository to project (best-effort)
try {
    $repoIdData = Invoke-GraphQl -Query 'query($o:String!,$r:String!){ repository(owner:$o,name:$r){ id } }' -Variables @{ o = $repo.OwnerLogin; r = $repo.Name }
    $linkMutation = 'mutation($projectId:ID!,$repositoryId:ID!){ linkProjectV2ToRepository(input:{projectId:$projectId,repositoryId:$repositoryId}){ repository{ id } } }'
    Invoke-GraphQl -Query $linkMutation -Variables @{ projectId = $projectId; repositoryId = $repoIdData.repository.id } | Out-Null
    Write-Ok "Linked repository to project."
}
catch {
    Write-Warn "Could not link repository automatically: $($_.Exception.Message)"
}

# Fields
$fields = Get-ProjectFields -ProjectId $projectId
$statusField = Ensure-SingleSelectField -ProjectId $projectId -FieldName "Status" -Options @(
    "Product Backlog", "Ready", "In Progress", "In Review", "Testing", "Done"
) -ExistingFields $fields
$fields = Get-ProjectFields -ProjectId $projectId

$priorityField = Ensure-SingleSelectField -ProjectId $projectId -FieldName "Priority" -Options @(
    "Critical", "High", "Medium", "Low"
) -ExistingFields $fields
$fields = Get-ProjectFields -ProjectId $projectId

$typeField = Ensure-SingleSelectField -ProjectId $projectId -FieldName "Work Item Type" -Options @(
    "Epic", "User Story", "Task", "Bug", "Technical Debt"
) -ExistingFields $fields
$fields = Get-ProjectFields -ProjectId $projectId

$pointsField = Ensure-SingleSelectField -ProjectId $projectId -FieldName "Story Points" -Options @(
    "1", "2", "3", "5", "8", "13"
) -ExistingFields $fields
$fields = Get-ProjectFields -ProjectId $projectId

$teamField = Ensure-SingleSelectField -ProjectId $projectId -FieldName "Team" -Options @(
    "Frontend", "Backend", "Testing", "DevOps"
) -ExistingFields $fields
$fields = Get-ProjectFields -ProjectId $projectId

$goalField = Ensure-TextField -ProjectId $projectId -FieldName "Sprint Goal" -ExistingFields $fields
$fields = Get-ProjectFields -ProjectId $projectId

$sprintField = Ensure-IterationField -ProjectId $projectId -FieldName "Sprint" -ExistingFields $fields
$fields = Get-ProjectFields -ProjectId $projectId

# Refresh field objects with options
function Get-FieldByName([string]$Name) {
    return ($fields | Where-Object { $_.name -eq $Name } | Select-Object -First 1)
}
$statusField = Get-FieldByName "Status"
$priorityField = Get-FieldByName "Priority"
$typeField = Get-FieldByName "Work Item Type"
$pointsField = Get-FieldByName "Story Points"
$teamField = Get-FieldByName "Team"
$goalField = Get-FieldByName "Sprint Goal"
$sprintField = Get-FieldByName "Sprint"

Write-Warn "Create these Project VIEWS manually once (API view creation is limited):"
Write-Host "  1) Product Backlog - Table - group Work Item Type - sort Priority"
Write-Host "  2) Current Sprint - Board - filter current iteration - group Status"
Write-Host "  3) Team Work - Board - group Team"
Write-Host "  4) Bugs - Table - filter Work Item Type = Bug"
Write-Host "  5) Roadmap - Roadmap - group by Epic (or parent issue links)"

# Issues
$existingTitles = Get-ExistingIssueTitles
$issueMap = @{}  # key -> number

Write-Info "Creating Epics..."
foreach ($e in $seed.epics) {
    $num = New-IssueIfMissing -Title $e.title -Body $e.body -Labels @($e.labels) -ExistingTitles $existingTitles
    $issueMap[$e.key] = $num
    $existingTitles += $e.title
}

Write-Info "Creating User Stories..."
foreach ($s in $seed.stories) {
    $body = $s.body
    if ($s.epicKey -and $issueMap.ContainsKey($s.epicKey)) {
        $body = "**Parent Epic:** #$($issueMap[$s.epicKey])`n`n" + $body
    }
    $num = New-IssueIfMissing -Title $s.title -Body $body -Labels @($s.labels) -ExistingTitles $existingTitles
    $issueMap[$s.key] = $num
    $existingTitles += $s.title
}

Write-Info "Creating Sprint 1 Tasks..."
foreach ($t in $seed.tasks) {
    $body = $t.body
    if ($t.parentStoryKey -and $issueMap.ContainsKey($t.parentStoryKey)) {
        $body = $body -replace '## Parent user story\r?\nRegister a new account', "## Parent user story`n#$($issueMap[$t.parentStoryKey])"
        $body = $body -replace '## Parent user story\r?\nLog in', "## Parent user story`n#$($issueMap[$t.parentStoryKey])"
        $body = $body -replace '## Parent user story\r?\nBasic account validation', "## Parent user story`n#$($issueMap[$t.parentStoryKey])"
        if ($body -notmatch 'Parent user story\n#') {
            $body = "**Parent user story:** #$($issueMap[$t.parentStoryKey])`n`n" + $body
        }
    }
    $num = New-IssueIfMissing -Title $t.title -Body $body -Labels @($t.labels) -ExistingTitles $existingTitles
    $issueMap[$t.title] = $num
    $existingTitles += $t.title
}

# Add to project + set fields
Write-Info "Adding issues to project and setting fields..."
$ownerRepo = $repo.NameWithOwner.Split('/')
$ownerName = $ownerRepo[0]
$repoName = $ownerRepo[1]
$sprint1Goal = $seed.sprint1.goal

function Apply-ItemFields {
    param(
        [int]$Number,
        [string]$WorkType,
        [string]$Priority,
        [string]$Points,
        [string]$Team,
        [string]$Status,
        [switch]$Sprint1
    )
    $contentId = Get-IssueNodeId -Number $Number -Owner $ownerName -Repo $repoName
    $itemId = Add-IssueToProject -ProjectId $projectId -ContentId $contentId
    if (-not $itemId) {
        $itemId = Find-ItemIdForIssue -ProjectId $projectId -IssueNodeId $contentId
    }
    if (-not $itemId) {
        Write-Warn "Could not resolve project item for #$Number"
        return
    }
    Set-SingleSelect -ProjectId $projectId -ItemId $itemId -FieldId $typeField.id -OptionId (Get-OptionId $typeField $WorkType)
    if ($Priority) {
        Set-SingleSelect -ProjectId $projectId -ItemId $itemId -FieldId $priorityField.id -OptionId (Get-OptionId $priorityField $Priority)
    }
    if ($Points) {
        Set-SingleSelect -ProjectId $projectId -ItemId $itemId -FieldId $pointsField.id -OptionId (Get-OptionId $pointsField "$Points")
    }
    if ($Team) {
        Set-SingleSelect -ProjectId $projectId -ItemId $itemId -FieldId $teamField.id -OptionId (Get-OptionId $teamField $Team)
    }
    if ($Status) {
        Set-SingleSelect -ProjectId $projectId -ItemId $itemId -FieldId $statusField.id -OptionId (Get-OptionId $statusField $Status)
    }
    if ($Sprint1 -and $goalField) {
        Set-TextFieldValue -ProjectId $projectId -ItemId $itemId -FieldId $goalField.id -Text $sprint1Goal
    }
    if ($Sprint1 -and $sprintField -and $sprintField.configuration.iterations) {
        $iter = @($sprintField.configuration.iterations) | Where-Object { $_.title -match 'Sprint 1' } | Select-Object -First 1
        if (-not $iter) { $iter = @($sprintField.configuration.iterations) | Select-Object -First 1 }
        if ($iter) {
            $m = 'mutation($projectId:ID!,$itemId:ID!,$fieldId:ID!,$iterationId:String!){ updateProjectV2ItemFieldValue(input:{projectId:$projectId,itemId:$itemId,fieldId:$fieldId,value:{iterationId:$iterationId}}){ projectV2Item{ id } } }'
            try {
                Invoke-GraphQl -Query $m -Variables @{
                    projectId   = $projectId
                    itemId      = $itemId
                    fieldId     = $sprintField.id
                    iterationId = $iter.id
                } | Out-Null
            }
            catch {
                Write-Warn "Could not set Sprint iteration on #$Number : $($_.Exception.Message)"
            }
        }
    }
}

foreach ($e in $seed.epics) {
    Apply-ItemFields -Number $issueMap[$e.key] -WorkType "Epic" -Priority ($(if ($e.labels -match 'critical') { 'Critical' } elseif ($e.labels -match 'high') { 'High' } else { 'Medium' })) -Status "Product Backlog"
}

foreach ($s in $seed.stories) {
    $status = if ($s.sprint1) { "Ready" } else { "Product Backlog" }
    Apply-ItemFields -Number $issueMap[$s.key] -WorkType "User Story" -Priority $s.priority -Points $s.points -Status $status -Sprint1:$([bool]$s.sprint1)
}

foreach ($t in $seed.tasks) {
    $num = $issueMap[$t.title]
    $status = "Ready"
    Apply-ItemFields -Number $num -WorkType "Task" -Team $t.team -Status $status -Sprint1
}

Write-Host ""
Write-Ok "Setup finished."
Write-Host "Project URL: $($project.url)"
Write-Host "Repository:  https://github.com/$($repo.NameWithOwner)"
Write-Host ""
Write-Host "Next steps:"
Write-Host "  1. Open the Project and create the five views listed above."
Write-Host "  2. Confirm Sprint iteration dates (1-week)."
Write-Host "  3. Invite students as collaborators."
Write-Host "  4. Follow docs/agile/instructor-guide.md"
Write-Host ""
