# C: 드라이브 용량 관리 가이드 (Hyper-V)

작성일: 2026-09-03
대상 PC: LENOVA-1104

---

## 1. 이번에 무슨 일이 있었나

- C: 406 GB 중 **여유 4.4 GB (1.1%)** 까지 떨어짐
- 파일 탐색으로 잡히는 용량은 ~98 GB뿐 → **약 260 GB가 안 보임**
- 정체: `C:\ProgramData\Microsoft\Windows\Virtual Hard Disks` 안의 Hyper-V 가상 디스크
  (ACL 보호 폴더라 일반 스캔·탐색기에서 크기가 안 보임)

### 원인 3가지
1. **자동 검사점(Automatic Checkpoint)** — VM 켤 때마다 `.avhdx` 차등 디스크가 자동 생성됨.
   Hyper-V 관리자 GUI에는 "검사점 없음"으로 보였지만 실제로는 avhdx 체인이 물려 있었고
   병합이 안 된 채 ~64 GB 누적.
2. **동적 VHDX는 저절로 안 줄어든다** — 게스트(Ubuntu) 안에서 파일을 지워도
   VHDX는 그 블록을 계속 "사용 중"으로 인식. 디스크 4개가 각 ~50 GB로 비대해짐.
3. **전부 C: 한 곳에** — VM 저장소가 C:에만 있고 여유 완충이 없음.
   동적 디스크 4개의 최대 크기 합(508 GB)이 C: 용량(406 GB)을 초과(초과 할당).

### 조치 결과
| 작업 | 결과 |
|---|---|
| 고아 검사점(avhdx) 병합 | **+약 70 GB** (핵심) |
| 전 VM 자동 검사점 비활성화 | 재발 방지 |
| noble-04.vhdx 로 VM "noble-04" 생성 | 완료 (세대2 / 6 vCPU / 6 GB / external-net) |
| `Optimize-VHD -Mode Full` | 0 GB 회수 (아래 설명) |
| **최종 C: 여유 공간** | **4.4 GB → 107 GB** |

`Optimize-VHD`가 0 GB인 이유: 리눅스 게스트가 TRIM(discard)을 안 보내서
VHDX가 어떤 블록이 비었는지 모름. 호스트에서 압축해도 줄일 게 없음.
→ 해결은 **게스트 안에서 `fstrim`** 후 압축 (5번 참고).

---

## 2. 즉시 설정 (1회, 관리자 PowerShell)

```powershell
# 자동 검사점 영구 OFF (이미 적용됨 - 기존 VM 4개)
Get-VM | Set-VM -AutomaticCheckpointsEnabled $false

# 신규 VM 저장 기본 경로를 D:로 변경 (기존 VM은 영향 없음)
New-Item -ItemType Directory -Force 'D:\Hyper-V\Virtual Hard Disks' | Out-Null
Set-VMHost -VirtualHardDiskPath 'D:\Hyper-V\Virtual Hard Disks' -VirtualMachinePath 'D:\Hyper-V'

# (선택) 동적 디스크 최대 크기를 현실적으로 축소 - VM 끄고, 실사용량보다 크게
#   먼저 게스트에서 df -h 로 실사용 확인 후:
# Resize-VHD -Path 'C:\ProgramData\Microsoft\Windows\Virtual Hard Disks\noble-01.vhdx' -SizeBytes 45GB
```

---

## 3. 게스트(Ubuntu)마다 1회 - 자동 TRIM 켜기

각 VM 안에서:

```bash
sudo systemctl enable --now fstrim.timer   # 주간 자동 trim (Ubuntu 기본 ON인 경우 많음)
systemctl status fstrim.timer              # 활성 확인
sudo fstrim -av                            # 지금 한 번 즉시 실행
```

이후로는 VHDX가 빈 블록을 인식하므로 호스트 `Optimize-VHD`가 실제로 공간을 회수함.

---

## 4. 정기 점검 (월 1회 권장)

1. VM별: 부팅 → 게스트에서 아래 실행 → 종료
   ```bash
   sudo apt clean
   sudo journalctl --vacuum-size=200M
   sudo fstrim -av
   ```
2. VM 모두 끈 뒤 관리자 PowerShell에서 압축 (6번 스크립트 사용)
3. 검사점은 필요할 때만 수동 생성하고 **작업 끝나면 즉시 삭제(병합)**
4. WSL 디스크도 압축:
   ```powershell
   wsl --shutdown
   $p = "$env:LOCALAPPDATA\Packages\CanonicalGroupLimited.Ubuntu_79rhkp1fndgsc\LocalState\ext4.vhdx"
   Optimize-VHD -Path $p -Mode Full   # 안 되면 diskpart compact vdisk
   ```
5. Windows 정리:
   ```powershell
   cleanmgr
   Dism /Online /Cleanup-Image /StartComponentCleanup
   ```

---

## 5. 구조적 개선 (권장)

- **VM 전용 SSD 추가**가 근본 해결. D:는 59 GB뿐이라 부족.
  새 디스크 장착 후 VM 이동:
  ```powershell
  Stop-VM noble-01
  Move-VMStorage -VMName noble-01 -DestinationStoragePath 'E:\Hyper-V\noble-01'
  ```
- C: 여유 15% 미만 시 알림 (7번 예약 작업)

---

## 6. 월간 압축 스크립트 (VM 모두 끈 상태에서 관리자 실행)

`C:\Users\mirin\Desktop\compact-vms.ps1` 로 저장해두고 필요 시 우클릭 → 관리자 실행:

```powershell
$ErrorActionPreference = 'Continue'
$dir = 'C:\ProgramData\Microsoft\Windows\Virtual Hard Disks'
$before = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace/1GB
"BEFORE C: free = {0:N1} GB" -f $before

$running = Get-VM | Where-Object State -ne 'Off'
if ($running) { "먼저 VM을 모두 끄세요: $($running.Name -join ', ')"; return }

Get-ChildItem "$dir\*.vhdx" -Force | ForEach-Object {
    $p = $_.FullName; $b = $_.Length/1GB
    try {
        Mount-VHD -Path $p -ReadOnly -NoDriveLetter -ErrorAction Stop
        Optimize-VHD -Path $p -Mode Full -ErrorAction Stop
        Dismount-VHD -Path $p -ErrorAction Stop
        "  {0}: {1:N2} -> {2:N2} GB" -f $_.Name, $b, ((Get-Item $p).Length/1GB)
    } catch {
        "  {0}: 실패 - {1}" -f $_.Name, $_.Exception.Message
        Dismount-VHD -Path $p -ErrorAction SilentlyContinue
    }
}
$after = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace/1GB
"AFTER  C: free = {0:N1} GB  (회수 {1:N1} GB)" -f $after, ($after-$before)
```

---

## 7. C: 여유 공간 경보 예약 작업 (관리자 1회)

```powershell
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument @'
-NoProfile -WindowStyle Hidden -Command "$d=Get-CimInstance Win32_LogicalDisk -Filter \"DeviceID='C:'\"; $pct=$d.FreeSpace/$d.Size*100; if($pct -lt 15){ msg * ('C: 여유 공간 {0:N1} GB ({1:N0}%) - 정리 필요' -f ($d.FreeSpace/1GB), $pct) }"
'@
$trigger = New-ScheduledTaskTrigger -Daily -At 10am
Register-ScheduledTask -TaskName 'C드라이브 용량 경보' -Action $action -Trigger $trigger -RunLevel Highest -Description '매일 C: 여유 15% 미만이면 알림'
```

---

## 참고: 현재 VM 구성

| VM | 세대 | vCPU | 메모리 | 디스크(동적, 최대127GB) | 자동검사점 |
|---|---|---|---|---|---|
| noble-01 | 2 | 4 | 4 GB | noble-01.vhdx (~52 GB) | OFF |
| noble-02 | 2 | 6 | 6 GB | noble-02.vhdx (~47 GB) | OFF |
| noble-03 | 2 | 6 | 6 GB | noble-03.vhdx (~51 GB) | OFF |
| noble-04 | 2 | 6 | 6 GB | noble-04.vhdx (~49 GB) | OFF |

저장 위치: `C:\ProgramData\Microsoft\Windows\Virtual Hard Disks\`
스위치: external-net / 보안 부팅: 꺼짐 (리눅스)
