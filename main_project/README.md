# main_project: 최종 설계

- 합성 top: `main_top` · 핀 제약: `main.xdc` · 시뮬레이션 top: `tb_main`
- Vivado 프로젝트 만드는 법은 저장소 루트 README 참고. 배선은 `sensor_test`와 같습니다.

> **현재 상태**: 시뮬레이션 검증까지 완료. 합성·보드 테스트 전.
> 판정 점수 기준값과 소리는 임시값입니다 (아래 "조정할 값" 참고).

## 사용법

| 조작 | 기능 |
|---|---|
| SW_B (START) | 다음 단계로 |
| SW_A (RESET) | 언제든 처음(①)으로 |

| 단계 | Text LCD | Full Color LED | 넘어가는 조건 |
|---|---|---|---|
| ① 연결 대기 | `CONNECT SENSORS` / `EEG:OK  HR:--` | 꺼짐 | 두 센서가 모두 OK면 `PRESS START`로 바뀜 → START |
| ② 기준 준비 | `ASK TRUE Q.` / `THEN PRESS START` | 꺼짐 | 참인 질문을 하고 START |
| ③ 기준 측정 | `BASELINE...` / `TIME LEFT 15s` | 파랑 | 15초 뒤 자동 |
| ④ 판별 준비 | `ASK TEST Q.` / `THEN PRESS START` | 꺼짐 | 판별할 질문을 하고 START |
| ⑤ 판별 측정 | `MEASURING...` / `TIME LEFT 15s` | 노랑 | 점수가 임계값에 닿으면 바로, 아니면 15초 뒤 |
| ⑥ 결과 | `LIE DETECTED` / `TRUTH` / `NO DATA (RETRY)` | 빨강 / 초록 / 흰색 | START → ④ (같은 기준으로 다음 질문) |

- 거짓: 빨강 LED + 낮은 부저음 3번 + 진동 1.5초 · 진실: 초록 LED + 도-미-솔
- `NO DATA`: 기준 측정 중에 유효한 센서 값이 하나도 없었을 때입니다. 전극과 센서 착용을 확인하고 다시 측정하세요.
- 피에조 소리를 들으려면 피에조 옆 DIP 스위치를 켜야 합니다.

**그 밖의 표시**
- 7-Segment: `[측정 중 남은 초 2자리] [빈칸 3자리] [Poor Signal 3자리]` (Poor 0 = 전극 접촉 양호, 200 = 미접촉)
- LED1: 뇌파 패킷 수신 · LED2: 박동 · LED3: 전극 접촉 양호 · LED4: 심박 측정 중 · LED5: START 버튼 눌림
- TFT LCD (800×480), 위에서 아래로:

| y 범위 | 내용 |
|---|---|
| 0\~29 | 단계 색 막대 (Full Color LED와 같은 색) |
| 40\~239 | 판정 점수 그래프: 가로 = 판별 측정 15초, 세로 = 점수(위 LIE / 아래 TRUTH, 1점 = 5px). 0\~임계 사이 어두운 빨강/초록, 임계 점선, 노란 점수선, 회색 현재 시각선. 결과 단계에서도 그대로 남음 |
| 270\~379 | 최근 100초 Attention(하늘색) / Meditation(초록) 막대 |
| 400\~469 | 숫자: BPM(빨강) · Attention(하늘색) · Meditation(초록), 각 숫자 오른쪽에 이름표 `BPM`·`ATT`·`MED`(같은 색), 오른쪽 끝 위에 박동 표시 |

## 판정 방법 (줄다리기 점수)

기준 측정(③) 15초 동안 BPM·Attention·Meditation의 평균을 구합니다.
판별 측정(⑤)이 시작되면 점수를 0으로 두고, **1초마다** 현재 값을 기준 평균과 비교해 점수를 더합니다.

| 항목 | +1 (거짓 쪽) | −1 (진실 쪽) |
|---|---|---|
| BPM | 기준 + `MARGIN_BPM` 초과 | 기준 − `MARGIN_BPM` 미만 |
| Attention | 기준 + `MARGIN_ATT` 초과 | 기준 − `MARGIN_ATT` 미만 |
| Meditation | 기준 − `MARGIN_MED` 미만 | 기준 + `MARGIN_MED` 초과 |

- 그 사이 값은 0점입니다. 1초에 −3 ~ +3점 움직입니다.
- Attention·Meditation은 그 순간 전극 접촉이 양호(Poor 0)할 때만 셉니다.
- 점수가 `+SCORE_TH` 이상 또는 `−SCORE_TH` 이하가 되면 바로 결과로 넘어갑니다.
- 15초가 끝나면 점수 > 0 이면 **거짓**, 0 이하면 **진실**입니다.

평균은 나누지 않고 곱셈으로 비교합니다: `현재 > 합/개수 + D` ⇔ `현재 × 개수 > 합 + D × 개수`

## 조정할 값 (`main_top` 파라미터)

| 파라미터 | 기본값 | 의미 |
|---|---|---|
| `MARGIN_BPM`, `MARGIN_ATT`, `MARGIN_MED` | 3, 5, 5 | 기준 평균에서 이만큼 넘게 벗어나야 점수 ±1 (**임시**, log_test 데이터로 결정) |
| `SCORE_TH` | 12 | 점수가 ±이 값에 닿으면 바로 판정 (**임시**). 12보다 크면 TFT의 LIE/TRUTH 글자가 그래프 칸을 벗어남 |
| `HR_MIN_MS`, `HR_MAX_MS` | 500, 1200 | 이 범위 밖 박동 간격은 BPM으로 안 씀(박동 놓침·이중 카운트 제거). 화면 BPM은 직전 값 유지 |
| `MEAS_SEC` | 15 | 측정 시간(초) |
| `BTN_ACTIVE_HIGH` | 1 | 버튼이 반대로 동작하면 0 |

## 모듈 구성

```
[input]                             [judge]                          [output]

TGAM -> uart_rx -> tgam_parser --+
                                 +--> feature_accum --> decision -----+--> rgb_led ------> Full Color LED
HR   -> pulse_in -> bpm_calc ----+     (base)          (score)        |       |
                                          ^                           |       v
BTN  -> btn_pulse -> main_fsm ------------+ clear, en, sec_tick (hit) |    tft_display --> TFT LCD
                        |                                             |
                        +-- state, sec_left --------------------------+--> alert --------> piezo, motor
                                                                      |
                                                                      +--> lcd_msg -> text_lcd_ctrl -> Text LCD
```

- `tft_display`는 단계 색(`rgb_led` 출력)과 점수 외에 Attention·Meditation·BPM을 센서 쪽에서 직접 받습니다.
- LED·7-Segment는 `main_top`에서 센서 값과 단계로 바로 표시합니다.

| 모듈 | 역할 |
|---|---|
| `main_top` | 전체 연결, LED·7-Segment 표시 |
| `tick_gen` | 1ms마다 1클럭 펄스 |
| `uart_rx` | TGAM UART 수신 (57600 8N1) |
| `tgam_parser` | ThinkGear 패킷 파서. Poor Signal, Attention, Meditation (Raw·EEG Power는 건너뜀) |
| `pulse_in` | 심박 펄스 → 박동 검출, 간격(ms) 측정 |
| `bpm_calc` | BPM = 60000 / 간격 (반복 뺄셈). 범위 밖 간격은 버림 |
| `btn_pulse` | 버튼 동기화, 눌린 순간 펄스 |
| `main_fsm` | 6단계 진행, 측정 시간 카운트, 1초 펄스, 점수가 임계값에 닿으면 판별 측정 조기 종료 |
| `feature_accum` | 기준 측정 구간의 BPM·Attention·Meditation 합과 개수 |
| `decision` | 줄다리기 점수 계산, 임계 도달(hit), 거짓/진실 판정 |
| `rgb_led` | 단계별 Full Color LED 색 |
| `alert` | 결과 소리(피에조 멜로디)와 진동 |
| `lcd_msg` | 단계별 Text LCD 문구 |
| `text_lcd_ctrl` | Text LCD(HD44780) 초기화와 글자 쓰기 |
| `seg8_driver` | 7-Segment 8자리 스캔 |
| `tft_display` | TFT 타이밍 생성, 점수·Att/Med 기록 버퍼, 화면 그리기 (프레임 버퍼 없이 좌표 비교) |

## 시뮬레이션

`tb_main`은 시간을 줄여(1ms → 10us, 측정 4초, `SCORE_TH` 3) 전체 과정을 확인합니다.
- 기준 60BPM, 판별 100BPM → 1초마다 +1, 3초에 임계 도달해 바로 거짓, 빨강 LED, 진동, 소리, LCD `LIE DETECTED`
- 같은 기준에서 판별 60BPM → 점수 0으로 4초 끝까지 → 진실, 초록 LED, LCD `TRUTH`
- 1400ms·400ms 박동 간격은 BPM에서 버림
- SW_A 리셋, TFT 한 화면 픽셀 수(800×480)

Vivado GUI에서는 Simulation Sources에 `tb_main.v`를 넣고 Run Simulation을 누릅니다. 명령줄에서는 이 폴더에서 다음을 실행합니다 (Git Bash 등 `*.v`가 펼쳐지는 셸 기준, Vivado `bin` 폴더가 PATH에 있어야 함).
```
xvlog *.v
xelab tb_main -s tb_main_sim
xsim tb_main_sim -R
```
마지막에 `errors = 0`이 나오면 통과입니다.

## 보드에서 확인할 것

- 버튼 극성(`BTN_ACTIVE_HIGH`)
- Full Color LED 노랑(R+G)이 노랗게 보이는지
- TFT가 25MHz 픽셀 클럭으로 표시되는지 (안 나오면 `tft_display.v` 주석 참고)
- Text LCD 표시
