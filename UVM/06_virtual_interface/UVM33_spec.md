# UVM33 — 응답이 두 클럭 뒤에 나오는 ALU 검증

제공 소스에 DUT와 두 interface가 있다. 명세를 읽고 같은 파일 아래에 UVM TB와 Top을 작성한다.

## DUT 계약

Top에서 10ns 주기의 clk와 공통 active-high 동기 reset을 만든다. 두 interface에 같은 clk와 reset을 연결한다. DUT는 `uvm33_alu dut(.req(req_bus), .rsp(rsp_bus));`처럼 연결한다.

| 인터페이스 | 신호 |
|---|---|
| `uvm33_req_if` | clk, reset, valid, op[1:0], a[7:0], b[7:0], tag[3:0] |
| `uvm33_rsp_if` | clk, reset, valid, error, data[7:0], tag[3:0] |

- reset=0이고 요청 valid=1인 상승 엣지 E0에서 요청 하나를 받는다. ready는 없으며 연속 요청이 가능하다.
- 응답은 E2 상승 엣지의 NBA 갱신 직후 유효하다. E0, E1, E2의 순서에서 E2는 **두 클럭 뒤**다. 응답 순서는 요청 순서와 같고, tag가 반복돼도 된다.
- 응답 valid=1이면 data/error/tag를 검사한다. tag는 요청 tag 그대로다. valid=0인 사이클에는 data/error/tag 모두 0이다.
- reset=1인 상승 엣지에서는 응답과 진행 중 요청을 모두 지운다. 그 엣지의 새 요청도 무시한다. 아직 응답되지 않은 reset 이전 요청은 이후에 나오면 안 된다.

| op | data | error |
|---|---|---|
| 00 | a+b. 합이 255 초과면 FF | 합이 255 초과면 1 |
| 01 | a-b. a가 b보다 작으면 00 | a가 b보다 작으면 1 |
| 10 | a XOR b | 0 |
| 11 | 00 | 1 |

Driver는 하강 엣지에서 구동하고 monitor는 상승 엣지 후 1ns에 샘플링한다. 상승 엣지에서 샘플링하는 SVA는 E2의 NBA 결과를 E3에 관찰한다. 첫 비교 전 초기 reset을 샘플링한다.

## 네가 작성할 TB

1. Factory에 등록한 item과 sequence를 만든다. directed를 먼저 실행하고 constrained random을 추가한다. Active driver는 `get_next_item`과 `item_done`을 사용한다. 마지막 item 이후 요청 valid를 내린다.
2. `test → env → request agent(ACTIVE), response agent(PASSIVE)`로 구성한다. 두 agent 모두 monitor를 갖고, request agent에만 driver/sequencer를 둔다. build 로그에 전체 경로와 모드를 출력한다. `uvm_config_db`로 각 component에 해당 interface를 연결한다.
3. Request monitor는 요청 신호를 로그로 남긴다. Response monitor는 config_db로 두 interface를 받아 매 상승 엣지 후 1ns에 요청과 응답을 함께 관찰한다. 매 사이클 reset, 사이클 번호, 요청 valid/op/a/b/tag, 응답 valid/data/error/tag를 새 observation 하나에 담아 보낸다.
4. Response monitor의 analysis_port를 scoreboard의 `uvm_analysis_imp`에 연결한다. scoreboard 클래스에 예상 응답 두 칸을 일반 변수로 선언한다. 각 칸은 `valid`, `data`, `error`, `tag`를 따로 저장한다. `write()`에서는 먼저 두 번째 칸을 현재 실제 응답과 비교한다. 그다음 첫 번째 칸을 두 번째 칸으로 옮기고, 현재 요청의 예상 결과를 첫 번째 칸에 넣는다. 요청이 없는 사이클에는 첫 번째 칸에 valid=0과 나머지 값 0을 넣는다. reset이면 그 사이클의 실제 응답이 모두 0인지 확인하고 두 칸을 비운다. 해당 사이클의 요청은 무시한다.
5. response monitor의 같은 포트를 `uvm_subscriber`에도 연결한다. 유효 응답만 sample하고 error, data 경계값을 커버한다. op별 성공·실패를 보려면 scoreboard에서 요청과 응답을 짝지은 뒤 별도로 샘플링한다. 요청·응답 수신 로그와 실제 비교 횟수를 남긴다.
6. SVA로 reset 후 응답 초기화와 응답 valid=0일 때 data/error/tag=0을 검사한다. `check_phase`에서 비교 횟수와 두 예상 칸의 valid가 모두 0인지 확인하고, `report_phase`에서 결과와 coverage를 출력한다. 마지막 응답을 실제로 비교한 뒤 objection을 내리고 timeout을 둔다.

## 필수 시나리오

- ADD 합이 정확히 255인 경우와 256인 경우.
- SUB에서 a=b와 a<b. XOR 및 불법 명령.
- 같은 tag로 연속 요청 세 개, 중간 idle 한 사이클.
- 요청이 진행 중일 때 reset. **응답이 나올 예정인 엣지**에 reset이 들어오는 경우도 검사한다.
- reset 직후 새 요청부터 정상 응답이 재개되는지 확인한다.
- 각 directed 입력에 대해 요청 엣지, 예상 응답 엣지와 data/error/tag를 먼저 적는다.
