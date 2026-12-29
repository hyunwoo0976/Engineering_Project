# UVM23 — 8비트 잔액 처리기 검증 명세

이 문서만 기준으로 UVM 테스트벤치를 작성한다. 제공된 UVM23.sv에는 interface와 DUT가 있으며, 의도적인 기능 오류가 포함되어 있다. 오류의 개수와 위치는 공개하지 않는다.

## 연결

- interface 타입은 `account_if`, 생성자 입력은 `clk`이다.
- DUT는 `account_dut`이고 포트 이름은 `bus`, 포트 타입은 `account_if.DUT`이다.
- Top에서 `account_if bus(clk);`와 `account_dut dut(.bus(bus));`로 연결할 수 있다.
- driver와 monitor는 `virtual account_if` 핸들로 접근한다. config_db 경로와 키는 작성자가 정한다.
- 클럭 주기는 10 ns, 초기값은 0으로 하여 5 ns부터 상승 에지가 발생하도록 한다.
- 제공 파일에는 UVM 클래스와 Top이 없다. import, 매크로 include, transaction, sequence, driver, observation, monitor, scoreboard, test, Top을 직접 추가한다.

## 신호

| 신호 | 방향(DUT 기준) | 폭 | 의미 |
|---|---|---|---|
| clk | 입력 | 1 | 상승 에지에서 처리 |
| reset | 입력 | 1 | active-high 동기 reset |
| valid | 입력 | 1 | 해당 상승 에지에 요청 한 건 접수 |
| op | 입력 | 2 | 명령 |
| amount | 입력 | 8 | 부호 없는 금액, 0~255 |
| balance | 출력 | 8 | 현재 잔액 |
| done | 출력 | 1 | 해당 에지에 접수한 요청의 처리 완료 |
| error | 출력 | 1 | 해당 요청의 오류 |

## 동작

reset이 가장 높은 우선순위이다. 상승 에지에서 reset=1이면 valid와 무관하게 balance=0, done=0, error=0이 된다. reset으로 들어온 요청은 처리하지 않는다. reset을 내린 뒤 다음 상승 에지부터 일반 요청을 받을 수 있다.

reset=0이고 valid=0이면 balance는 유지하고 done=0, error=0으로 갱신한다. 이때 op와 amount는 무시한다.

reset=0이고 valid=1이면 done=1로 갱신하며 다음 표를 적용한다. 표의 B는 해당 상승 에지 직전의 잔액이고 A는 접수한 amount이다. 모든 덧셈 비교는 올림을 보존하는 정수 범위로 계산한다.

| op | 명령 | 성공 조건 | 성공 시 balance | 실패 시 |
|---|---|---|---|---|
| 00 | 입금 | B+A <= 255 | B+A | 잔액 유지, error=1 |
| 01 | 출금 | A <= B | B-A | 잔액 유지, error=1 |
| 10 | 조회 | 항상 성공 | B 유지 | 해당 없음 |
| 11 | 불법 명령 | 항상 실패 | B 유지 | error=1 |

성공한 요청은 error=0이다. 금액 0의 입금과 출금은 합법이다. 조회와 불법 명령에서는 amount를 무시한다. 실패한 요청도 done=1이다. 오류 다음 클럭의 error는 그 다음 요청 또는 idle/reset 동작에 따라 새로 갱신한다.

valid를 여러 상승 에지 동안 1로 유지하면 매 상승 에지마다 요청이 한 건씩 처리된다. ready 신호와 backpressure는 없다.

## 타이밍

driver는 하강 에지에서 입력을 구동하고 다음 상승 에지까지 유지한다. DUT는 그 상승 에지에서 입력과 이전 잔액으로 계산하여 같은 에지의 NBA 영역에서 출력을 갱신한다. 추가 파이프라인 지연은 없다.

monitor는 학습용으로 상승 에지 뒤 1 ns에 입력과 갱신된 출력을 함께 읽어 매번 새로운 observation에 담는다. 그 사이 driver는 입력을 변경하지 않는다. scoreboard는 observation의 입력과 독립적으로 보관한 이전 예상 잔액으로 다음 예상값을 계산한다. 실제 balance를 다음 예상 잔액으로 사용하지 않는다.

초기 상태는 첫 reset 상승 에지 이후부터 보장된다. Top에서 reset=1, valid=0, op=00, amount=0으로 초기화하고 최소 두 상승 에지 동안 reset을 유지한 뒤 하강 에지에 내린다. 초기 reset 관찰은 scoreboard의 예상 상태도 초기화한다.

## 직접 설계할 검증

기본 명령, 금액 0, 경계값, 오류 후 복구, idle 동안 유지, 연속 요청, 요청과 reset의 동시 발생을 검증 계획에 포함한다. 필요한 입력값과 예상 결과는 직접 계산한다.

scoreboard는 balance, done, error를 모두 비교한다. 성공뿐 아니라 실패 로그에도 입력, 이전 예상 잔액, 예상 출력, 실제 출력을 기록한다. DUT 수정 전에 최초 실패를 재현하는 가장 짧은 요청 순서와 파형을 보관한다.

마지막에는 valid=0을 구동하고 필요한 관찰과 assertion 평가가 끝날 때까지 기다린 뒤 objection을 내린다. 무한 대기를 발견할 수 있게 테스트 timeout도 둔다.

## 제출할 내용

1. 검증 계획과 직접 계산한 요청별 예상 결과 표.
2. UVM23.sv에 추가한 테스트벤치.
3. 최초 실패의 시간, 재현 요청 순서, 명세 근거, 파형 관찰.
4. DUT 문제와 테스트벤치 문제 중 어느 쪽인지 판단한 근거.

발견한 오류는 먼저 보고하고 DUT 수정은 그 뒤에 진행한다.
