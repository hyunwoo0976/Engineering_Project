# UVM29 — active/passive agent 구성 과제

제공된 UVM29.sv에는 interface와 DUT가 있다. 명세대로 작성한 DUT이며 의도적인 오류를 넣지 않았다. UVM 클래스와 Top을 직접 작성한다.

## 연결

interface는 `mask_if(input logic clk)`이고 DUT는 `mask_dut(mask_if.DUT bus)`이다.

```systemverilog
mask_if bus(clk);
mask_dut dut(.bus(bus));
```

driver와 monitor의 virtual interface 타입은 `virtual mask_if`이다.

| 신호 | DUT 기준 방향 | 폭 | 의미 |
|---|---|---|---|
| clk | 입력 | 1 | 상승 에지에서 처리 |
| reset | 입력 | 1 | active-high 동기 reset |
| valid | 입력 | 1 | 해당 상승 에지의 쓰기 요청 |
| mask | 입력 | 2 | 바이트 선택 |
| data | 입력 | 16 | 쓸 값 |
| value | 출력 | 16 | 저장된 값 |
| done | 출력 | 1 | 해당 에지의 요청 완료 |

## 동작

reset이 최우선이다. 상승 에지에서 reset=1이면 valid/mask/data를 무시하고 value=0, done=0으로 갱신한다.

reset=0, valid=0이면 value를 유지하고 done=0으로 갱신한다. mask/data는 무시한다.

reset=0, valid=1이면 done=1로 갱신하고 다음 표를 적용한다. V는 해당 상승 에지 직전 저장값이다.

| mask[1:0] | 다음 value |
|---|---|
| 00 | V 유지 |
| 01 | {V[15:8], data[7:0]} |
| 10 | {data[15:8], V[7:0]} |
| 11 | data 전체 |

mask=00인 요청도 정상 요청으로 done=1이다. 연속 valid=1이면 매 상승 에지마다 처리한다. done은 요청마다 갱신하는 신호이므로 연속 요청에서는 연속으로 1일 수 있다. error/ready 신호는 없다.

## 시간 규칙

clk 초기값 0, 주기 10ns. Top은 reset=1, valid=0, mask=00, data=0으로 초기화한다. 초기 reset은 최소 두 상승 에지 유지한다. driver는 하강 에지에 입력을 구동한다. 출력은 다음 상승 에지의 NBA 영역에서 갱신된다. monitor는 상승 에지 뒤 1ns에 입력과 출력을 함께 읽어 새 observation에 담는다.

마지막 요청의 관찰과 비교가 끝날 때까지 objection을 유지한다. timeout도 둔다. 초기 reset 전 출력은 보장하지 않는다.

## UVM 구성

- test 아래 env 하나를 만든다.
- env 아래 같은 agent 클래스의 객체 두 개와 scoreboard 하나를 만든다.
- test의 config_db 설정으로 한 agent는 UVM_ACTIVE, 다른 agent는 UVM_PASSIVE로 설정한다.
- agent는 super.build_phase를 호출하고 get_is_active()로 구성을 선택한다.
- monitor는 두 agent 모두 생성한다. driver와 sequencer는 active에서만 생성·연결한다.
- driver 하나와 monitor 두 개에 Top의 동일한 실제 interface bus를 전달한다.
- passive agent의 monitor만 scoreboard에 연결한다.
- sequence는 active agent의 sequencer에서 실행한다.
- 클래스·핸들·객체 이름은 직접 정한다. 설정 경로는 create()의 객체 이름으로 맞춘다.

## sequence 요청

초기 reset 이후 아래 순서로 전송한다. data는 16진수이다. 요청별 예상 value/done은 직접 계산한다.

| 순서 | reset | valid | mask | data |
|---|---|---|---|---|
| 1 | 0 | 1 | 11 | 1234 |
| 2 | 0 | 1 | 01 | FFAA |
| 3 | 0 | 0 | 11 | FFFF |
| 4 | 0 | 1 | 10 | 5600 |
| 5 | 0 | 1 | 00 | FFFF |
| 6 | 1 | 1 | 11 | FFFF |

## 확인할 결과

agent 구성 로그에 전체 이름, 모드, driver/sequencer 핸들의 null 여부를 출력한다. 두 monitor는 전체 이름과 관찰값을 출력한다. 같은 에지의 monitor 로그는 두 건, scoreboard 비교는 한 건이어야 한다. 초기 reset과 추가 대기 클럭도 관찰되므로 전체 관찰 수는 sequence 요청 수보다 많을 수 있다.

scoreboard는 독립 예상 상태로 value와 done을 모두 비교한다. 비교 건수를 클래스 멤버로 누적해 종료 때 출력한다. reset과 idle도 실제 비교에 포함한다.

이번 과제의 목표는 active/passive 설정이 실제 객체 생성과 연결에 반영되는지 확인하는 것이다. 성공 후 두 agent에 monitor가 각각 존재하고 driver/sequencer는 한 쌍만 존재하는 이유를 설명한다.
