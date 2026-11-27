# ReskuAI: direct forward recovery-stage selection, reusable saved evidence.
# Run from PowerShell: powershell -ExecutionPolicy Bypass -File .\ReskuAI-Direct-Recovery-Stage.ps1
$ErrorActionPreference = 'Stop'
Set-Location 'C:\reskuai'

$apexPath = Join-Path (Get-Location).Path 'force-app\main\default\classes\ReskuRecoveryManagementService.cls'
$jsPath = Join-Path (Get-Location).Path 'force-app\main\default\lwc\reskuRecoveryManagement\reskuRecoveryManagement.js'
$htmlPath = Join-Path (Get-Location).Path 'force-app\main\default\lwc\reskuRecoveryManagement\reskuRecoveryManagement.html'
$paths = @($apexPath, $jsPath, $htmlPath)
foreach ($path in $paths) { if (-not (Test-Path -LiteralPath $path)) { throw "Missing file: $path" } }
$utf8 = New-Object System.Text.UTF8Encoding($false)
$apex = [System.IO.File]::ReadAllText($apexPath)
$js = [System.IO.File]::ReadAllText($jsPath)
$html = [System.IO.File]::ReadAllText($htmlPath)

function Replace-Once([string]$source, [string]$pattern, [string]$replacement, [string]$label) {
    $regex = [regex]::new($pattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)
    $matches = $regex.Matches($source)
    if ($matches.Count -ne 1) { throw "$label: expected exactly one matching block; found $($matches.Count). No files changed." }
    return $regex.Replace($source, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $replacement }, 1)
}

# Server: permit any FORWARD target stage, but never backwards or same stage.
$apex = Replace-Once $apex 'if \(currentIndex < 0 \|\| nextIndex != currentIndex \+ 1\) \{\s*throw new AuraHandledException\(''Recovery must advance one stage at a time\. Refresh and try again\.''\);\s*\}' @'
if (currentIndex < 0 || nextIndex <= currentIndex) {
            throw new AuraHandledException('Select a later recovery stage. Refresh and try again.');
        }
'@ 'Apex stage rule'

# One previously saved evidence reference qualifies, irrespective of the stage it was recorded in.
$apex = Replace-Once $apex '(?m)^\s*AND Recovery_Stage__c = :b\.Recovery_Status__c\s*\r?\n' '' 'Apex stage-specific evidence condition'
$apex = Replace-Once $apex "'Record recovery progress and an evidence reference before advancing this stage\.'" "'Record recovery progress and an evidence reference before updating recovery stage.'" 'Apex evidence message'

# Client: target options are only stages AFTER the current stage.
$js = Replace-Once $js '    busy = false;' @'
    busy = false;
    targetStatus = '';
'@ 'JS target state'
$js = Replace-Once $js '    get selectionIsRecovered\(\) \{ return !!this\.selectedBusiness\?\.isRecovered; \}' @'
    get selectionIsRecovered() { return !!this.selectedBusiness?.isRecovered; }
    get targetStageOptions() {
        const currentIndex = STAGES.indexOf(this.selectedBusiness?.recoveryStatus);
        return currentIndex < 0 ? [] : STAGES.slice(currentIndex + 1).map(value => ({ label: value, value }));
    }
    handleTargetStage(event) { this.targetStatus = event.detail.value; }
'@ 'JS target options'
$js = Replace-Once $js '            this\.selectedBusiness = this\.formatBusiness\(result\);' @'
            this.selectedBusiness = this.formatBusiness(result);
            this.targetStatus = this.selectedBusiness.nextStatus || '';
'@ 'JS selected business initialization'

# Replace only the existing action method; leave directory/search/pagination untouched.
$js = Replace-Once $js '    async handleAdvance\(\) \{.*?\n    \}\s*(?=\n\})' @'
    async handleAdvance() {
        if (this.busy || !this.selectedBusiness?.hasNext) return;
        const selected = this.selectedBusiness;
        const target = this.targetStatus;
        const currentIndex = STAGES.indexOf(selected.recoveryStatus);
        const targetIndex = STAGES.indexOf(target);
        if (currentIndex < 0 || targetIndex <= currentIndex) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Select a Recovery Stage',
                message: 'Choose a later recovery stage before updating.',
                variant: 'warning'
            }));
            return;
        }
        const isFinal = target === 'Fully Recovered';
        const confirmed = await LightningConfirm.open({
            label: isFinal ? 'Confirm Full Business Recovery' : 'Confirm Recovery Stage Update',
            message: `Update ${selected.businessName} from ${selected.recoveryStatus} to ${target}? This is an operator-confirmed update using previously recorded evidence, not independent evidence verification. Incident status will not change.`,
            variant: 'header', theme: 'warning'
        });
        if (!confirmed || this.busy || this.selectedBusinessId !== selected.businessId) return;
        this.busy = true;
        try {
            await changeRecoveryStatus({ businessId: selected.businessId, nextStatus: target });
            this.dispatchEvent(new ShowToastEvent({
                title: 'Recovery Updated', message: `${selected.businessName}: ${target}`, variant: 'success'
            }));
            await Promise.all([this.loadDirectory(), this.loadDetail(selected.businessId)]);
            this.dispatchEvent(new CustomEvent('recoveryupdated'));
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Recovery Update Failed',
                message: error.body?.message || error.message || 'Recovery update failed.', variant: 'error'
            }));
        } finally { this.busy = false; }
    }
'@ 'JS update handler'

# UI: keep the original actions container, replace the advance button and next-stage text.
$html = Replace-Once $html '<lightning-button variant="brand" label="Advance Recovery Stage" onclick=\{handleAdvance\} disabled=\{busy\}></lightning-button>\s*<span>Next: \{selectedBusiness\.nextStatus\}</span>' @'
<lightning-combobox label="Target recovery stage" value={targetStatus} options={targetStageOptions} onchange={handleTargetStage} disabled={busy}></lightning-combobox>
                        <lightning-button variant="brand" label="Update Recovery Stage" onclick={handleAdvance} disabled={busy}></lightning-button>
'@ 'HTML action controls'

# Verify the complete transformation BEFORE writing anything.
if ($apex.Contains('AND Recovery_Stage__c = :b.Recovery_Status__c') -or
    -not $apex.Contains('nextIndex <= currentIndex') -or
    -not $js.Contains('targetStageOptions') -or
    -not $js.Contains('nextStatus: target') -or
    -not $html.Contains('label="Update Recovery Stage"')) {
    throw 'Pre-write verification failed. No files changed.'
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupDir = Join-Path (Get-Location).Path "backups\direct-recovery-stage-$stamp"
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
foreach ($path in $paths) { Copy-Item -LiteralPath $path -Destination (Join-Path $backupDir ([System.IO.Path]::GetFileName($path))) }

[System.IO.File]::WriteAllText($apexPath, $apex, $utf8)
[System.IO.File]::WriteAllText($jsPath, $js, $utf8)
[System.IO.File]::WriteAllText($htmlPath, $html, $utf8)
Write-Host "PASS: Updated Apex, JS, HTML. Backup: $backupDir" -ForegroundColor Green

# Deploy exactly the changed Apex class and LWC bundle.
sf project deploy start --source-dir force-app/main/default/classes/ReskuRecoveryManagementService.cls --source-dir force-app/main/default/lwc/reskuRecoveryManagement --target-org KobentraAI --test-level NoTestRun --wait 10
if ($LASTEXITCODE -ne 0) { throw "Deployment failed. Original files backed up in: $backupDir" }
Write-Host 'SUCCESS: Recovery stage selector deployed. Refresh Salesforce with Ctrl+Shift+R.' -ForegroundColor Green
