# UVM24 — 8비트 상태 레지스터 검증 명세

명세만 기준으로 테스트벤치를 작성한다. UVM24.sv의 interface와 DUT를 사용한다. DUT에는 의도적인 기능 오류가 포함되어 있다. 오류 개수와 위치는 공개하지 않는다.

## 연결과 신호

interface는 `register_if(input logic clk)`, DUT는 `register_dut(register_if.DUT bus)`이다. Top의 연결 예시는 `register_if bus(clk);`와 `register_dut dut(.bus(bus));`이다.

| 신호 | DUT 기준 방향 | 폭 | 의미 |
|---|---|---|---|
| clk | 입력 | 1 | 상승 에지에서 처리 |
| reset | 입력 | 1 | active-high 동기 reset |
| valid | 입력 | 1 | 해당 에지의 요청 접수 여부 |
| op | 입력 | 2 | 명령 |
| data | 입력 | 8 | 부호 없는 입력값 |
| value | 출력 | 8 | 저장된 값 |
| done | 출력 | 1 | 해당 에지의 요청 처리 완료 |
| error | 출력 | 1 | 해당 에지의 오류 여부 |

## 동작 규칙

V는 상승 에지 직전 저장값, D는 그 에지에 접수한 data이다. 덧셈은 올림을 포함하여 0~510 범위에서 판단한다.

reset이 최우선이다. 상승 에지에서 reset=1이면 valid와 무관하게 value=0, done=0, error=0이 된다. 그 에지의 요청은 처리하지 않는다.

reset=0, valid=0이면 value는 유지하고 done=0, error=0으로 갱신한다. op와 data는 무시한다. 이전 요청이 실패했어도 이 규칙을 적용한다.

reset=0, valid=1이면 done=1이며 다음 표를 적용한다.

| op | 기능 | 다음 value | error |
|---|---|---|---|
| 00 | 값 쓰기 | D로 교체 | 0 |
| 01 | 누적 덧셈 | V+D가 255 이하이면 V+D | 성공이면 0 |
| 01 | 누적 덧셈 실패 | V+D가 255 초과이면 V 유지 | 1 |
| 10 | 저장값 XOR | V XOR D | 0 |
| 11 | 불법 명령 | V 유지, D 무시 | 1 |

data=0도 합법이다. value는 성공한 쓰기·덧셈·XOR 또는 reset에 의해서만 변경된다. error는 각 클럭의 입력에 따라 새로 결정하며, 오류가 자동으로 다음 클럭까지 유지되는 sticky 신호가 아니다.

valid가 연속으로 1이면 매 상승 에지마다 요청 한 건이 처리된다. ready와 backpressure는 없다.

## 타이밍과 초기화

- 클럭은 초기값 0, 주기 10 ns로 한다.
- Top은 reset=1, valid=0, op=00, data=0으로 초기화한다. 최소 두 상승 에지 동안 reset을 유지한 뒤 하강 에지에 내린다.
- driver는 하강 에지에서 입력을 구동하고 다음 상승 에지까지 유지한다.
- DUT는 해당 상승 에지의 NBA 영역에서 출력을 갱신한다. 추가 파이프라인 지연은 없다.
- monitor는 상승 에지 뒤 1 ns에 입력과 출력을 읽어 매번 새로운 observation을 생성한다.
- 마지막 요청의 monitor/scoreboard 처리가 완료된 뒤 test를 종료한다. 테스트 timeout도 둔다.

## 작성할 검증 환경

transaction, sequence, driver, observation, monitor, scoreboard, test, Top을 직접 작성한다. virtual interface는 config_db로 전달하고 monitor와 scoreboard는 analysis port로 연결한다.

scoreboard는 observation에 기록된 입력과 자신이 보관하는 이전 예상값으로 계산한다. DUT의 실제 value를 예상 상태의 시작값으로 사용하지 않는다. value, done, error를 모두 비교한다.

scoreboard 로그에는 입력, 이전 예상값, 예상 출력, 실제 출력을 포함한다. 비교 횟수는 클래스 멤버 변수로 누적하고 종료 시 출력한다. reset/idle 샘플과 요청 샘플의 수를 구분하여 설명할 수 있어야 한다.

## 직접 정할 테스트

기본 명령, 0과 255 경계, 덧셈 overflow, XOR의 비트 패턴, 오류 전후의 상태 변화, idle, 연속 요청, reset 우선순위를 검증 계획에 포함한다. 구체적인 요청 순서와 예상 결과는 직접 작성한다.

먼저 검증 계획과 요청별 예상 결과 표를 작성하고 실행한다. 오류 발견 시 DUT를 수정하기 전에 재현 가능한 짧은 요청 순서, 실패 시간, 파형, 명세 근거를 기록한다. 그 뒤 원인을 설명하고 수정·재실행한다.
