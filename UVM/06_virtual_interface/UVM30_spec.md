# UVM30 — active/passive agent와 경계 카운터

제공 interface와 DUT는 명세대로 작성했으며 고의적인 오류가 없다. UVM 테스트벤치와 Top을 직접 작성한다.

## 연결과 신호

interface는 `counter_if(input logic clk)`이며 DUT는 `counter_dut(counter_if.DUT bus)`이다. Top에서 `counter_if bus(clk); counter_dut dut(.bus(bus));`로 연결한다. virtual interface 타입은 `virtual counter_if`이다.

입력은 1비트 clk/reset/valid, 2비트 op, 8비트 data이다. 출력은 8비트 count, 1비트 done/error이다. 모든 숫자는 부호 없는 값이다.

## 명세

상승 에지에서 처리한다. reset=1은 최우선으로 count=0, done=0, error=0을 만든다. active-high 동기 reset이다.

reset=0, valid=0은 count 유지, done=0, error=0이다. 나머지 입력은 무시한다.

reset=0, valid=1은 done=1이며 아래 동작을 수행한다.

| op | 기능 | 동작 |
|---|---|---|
| 00 | 쓰기 | count=data, error=0 |
| 01 | 증가 | count<255이면 1 증가하고 error=0. 255이면 유지하고 error=1 |
| 10 | 감소 | count>0이면 1 감소하고 error=0. 0이면 유지하고 error=1 |
| 11 | 조회 | count 유지, error=0 |

쓰기 이외 명령은 data를 무시한다. error는 각 에지의 입력으로 새로 결정된다. 연속 valid=1은 에지마다 요청을 처리한다. ready는 없다.

## UVM 계층

test가 이름 LAB인 env를 만든다. env는 같은 agent 클래스의 객체 producer와 observer, scoreboard 객체 checker를 만든다. test가 producer를 UVM_ACTIVE, observer를 UVM_PASSIVE로 설정한다.

각 agent는 monitor 객체 probe를 항상 만든다. active에서만 driver 객체 drive와 sequencer 객체 sqr을 생성·연결한다. 두 monitor와 한 driver는 모두 동일한 bus를 사용한다. observer의 probe만 checker에 연결한다. sequence는 producer의 sequencer에서 시작한다.

agent의 build_phase 마지막에 전체 이름, mode, driver/sequencer의 null 여부를 출력한다. 두 monitor는 관찰마다 전체 이름과 입력·출력을 출력한다. checker는 독립 예상 상태로 count/done/error를 비교하고 클래스 멤버에 비교 횟수를 누적한다.

## 시간과 자극

clk 초기 0, 주기 10ns. Top은 reset=1, valid=0, op=00, data=0으로 초기화한다. 두 상승 에지 이상 reset을 유지한 뒤 하강 에지에 내린다. driver는 하강 에지에 구동하고 monitor는 상승 에지 뒤 1ns에 새 observation을 만들어 관찰한다. 마지막 관찰까지 objection을 유지하고 timeout을 둔다.

초기화 후 다음을 순서대로 수행한다. 예상 결과는 직접 작성한다.

1. 254 쓰기.
2. 증가 두 번.
3. 조회.
4. idle.
5. 감소.
6. 0 쓰기.
7. 감소.
8. 증가.
9. valid=1과 reset=1을 동시에 적용.

증가·감소·조회·idle에서는 data에 8'hA5를 넣어 무시되는지 확인한다. 랜덤 자극은 위 directed 요청 뒤에 선택적으로 추가한다.

두 monitor 로그는 같은 에지에 각각 한 번, scoreboard 비교는 한 번이어야 한다. passive의 driver/sequencer가 null인지 로그로 증명한다. 초기 reset과 종료 대기 샘플도 비교 횟수에 포함될 수 있다.
