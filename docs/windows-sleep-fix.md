# Windows 11 매일 자동 절전/깨우기 스케줄러 설정

## 문제

작업 스케줄러로 PC를 자동 wake/sleep 하려 했으나, 스케줄러가 절전 진입 시 다음 wake가 동작하지 않음.

---

## 해결 방법

### 1단계: 무인 절전 모드 시간 제한 비활성화

관리자 권한 PowerShell에서 숨겨진 설정 항목 표시:

```powershell
powercfg -attributes SUB_SLEEP 7bc4a2f9-d8fc-4469-b07b-33eb785aaca0 -ATTRIB_HIDE
```

이후 제어판 → 전원 옵션 → 설정 변경 → 고급 전원 관리 옵션 설정 변경

[절전] 항목에 **[무인 절전 모드 시간 제한]** 이 나타나면:

- 배터리 사용: **0분**
- 전원 사용: **0분**

### 2단계: 스케줄러 등록

관리자 권한 PowerShell에서 실행:

```powershell
# 관리자 권한 확인
if (!([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")) {
    Write-Host "오류: 반드시 '관리자 권한'으로 실행해야 합니다!" -ForegroundColor Red
    exit
}

# 기존 작업 삭제 (중복 방지)
Unregister-ScheduledTask -TaskName "Daily_GoToSleep" -Confirm:$false -ErrorAction SilentlyContinue
Unregister-ScheduledTask -TaskName "Daily_WakeUp" -Confirm:$false -ErrorAction SilentlyContinue

# [작업 1] 매일 오후 21:00 절전 모드 진입
$sleepAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-Command ""Add-Type -Assembly System.Windows.Forms; [System.Windows.Forms.Application]::SetSuspendState([System.Windows.Forms.PowerState]::Suspend, `$false, `$false)"""
$sleepTrigger = New-ScheduledTaskTrigger -Daily -At "9:00PM"
Register-ScheduledTask -TaskName "Daily_GoToSleep" -Action $sleepAction -Trigger $sleepTrigger -User "SYSTEM" -Force

# [작업 2] 매일 오전 09:00 깨우기
$wakeCommand = "Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point(500,500)"
$wakeAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-Command ""$wakeCommand"""
$wakeTrigger = New-ScheduledTaskTrigger -Daily -At "9:00AM"
$settings = New-ScheduledTaskSettingsSet -WakeToRun -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName "Daily_WakeUp" -Action $wakeAction -Trigger $wakeTrigger -Settings $settings -User "SYSTEM" -Force

Write-Host "--- 매일 스케줄 등록 완료 ---" -ForegroundColor Green
Write-Host "1. 매일 오후 09:00 (21:00) : 절전 모드 진입"
Write-Host "2. 매일 오전 09:00 (09:00) : 자동 깨우기"
Write-Host "※ 반드시 '시스템 무인 절전 시간 제한'이 0분으로 설정되어 있어야 합니다."
```

---

## 핵심 포인트

- `SetSuspendState`로 절전 진입 + `-WakeToRun` 옵션 조합이 핵심
- 무인 절전 모드 시간 제한을 0으로 설정해야 wake 후 재진입 방지됨
- `Daily_WakeUp` 태스크의 `-WakeToRun` 설정이 RTC wake alarm 역할
