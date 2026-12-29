# UVM31 — 사용량과 한도를 관리하는 장치

## 목표
명세만 보고 독립 예상 모델과 UVM 검증 환경을 작성한다. 제공 DUT에는 의도적인 기능 버그가 정확히 하나 있다. DUT를 읽기 전에 실패 입력과 expected/actual 로그를 확보한다.

## 포트와 시간
- interface: `quota_if(input logic clk)`, DUT: `quota_dut`, interface 포트 이름: `bus`.
- 입력: `reset`, `valid` 각 1비트, `op[1:0]`, `amount[7:0]`.
- 출력: `used[7:0]`, `limit[7:0]`, `done`, `error`.
- 클럭 주기 10ns. 모든 동작은 상승 엣지에 이루어지며 reset은 동기식, 가장 높은 우선순위다.
- reset이면 used=0, limit=200, done=0, error=0. valid/op/amount는 무시한다.
- reset=0, valid=0이면 used/limit 유지, done=0, error=0.
- reset=0, valid=1이면 매 상승 엣지에 요청 하나를 처리하고 done=1이다. 연속 요청 가능, ready 없음.
- error는 현재 요청의 결과다. 이전 요청의 error를 다음 요청으로 이어가지 않는다.
- 출력은 해당 상승 엣지의 NBA 갱신 후 유효하다. Driver는 하강 엣지에 입력을 구동하고 monitor는 상승 엣지 후 1ns에 관찰한다.

## 명령
B는 처리 엣지 직전 used, L은 직전 limit, A는 amount다. 아래 산술은 수학적 정수 기준이다.

| op | 동작 | 정상 처리 | 실패 처리 |
|---|---|---|---|
| 00 | 한도 설정 | A >= B이면 limit=A, used 유지, error=0 | A < B이면 두 상태 유지, error=1 |
| 01 | 사용량 추가 | B+A <= L이면 used=B+A, limit 유지, error=0 | B+A > L이면 두 상태 유지, error=1 |
| 10 | 사용량 반환 | A <= B이면 used=B-A, limit 유지, error=0 | A > B이면 두 상태 유지, error=1 |
| 11 | 조회 | 두 상태 유지, error=0. amount 무시 | 없음 |

done은 실패 요청에서도 1이다. 상태는 항상 0 <= used <= limit <= 255여야 한다. 0만큼 추가/반환도 정상 요청이다.

## 직접 작성할 환경
`test -> env("WORK") -> 같은 agent 클래스의 source(ACTIVE), audit(PASSIVE)`.
두 agent는 같은 interface를 공유한다. 두 monitor는 항상 생성하고 각자의 전체 이름과 모든 입출력을 출력한다. Driver/sequencer는 source에만 생성한다. audit monitor의 analysis_port만 scoreboard에 연결한다.

- agent build_phase 마지막에 전체 경로, mode, driver/sequencer null 여부를 출력한다.
- item, sequence, driver, observation, monitor, agent, env, scoreboard, test, Top을 작성한다.
- scoreboard는 used/limit을 클래스 멤버로 독립 계산한다. 실제 출력을 다음 예상 상태로 복사하지 않는다. 네 출력 모두 비교하고 비교 횟수를 누적한다.
- 최소 reset/idle 동작을 SVA로 검사한다. SVA의 샘플 시점과 NBA 갱신 시점을 구분한다.
- covergroup은 유효 요청에서 op와 error를 sample하고 cross한다. 설정/추가/반환은 성공과 실패를 모두 목표로 한다. 조회 실패 조합은 명세상 불가능하므로 제외한다. op만 100%라고 경계 검증 완료로 판단하지 않는다.

## 검증 계획
먼저 예상 결과를 직접 적고 directed test를 작성한 뒤 random을 추가한다.
- reset과 valid 동시 입력 및 실행 중 reset.
- limit 0, 1, 200, 255 설정.
- 현재 used보다 낮은 한도 설정 거부, 같은 한도 설정 허용.
- used가 한도와 정확히 같아지는 추가, 한도를 넘는 추가.
- amount=0, 1, 127, 128, 254, 255 등 큰 값과 작은 값의 조합.
- 전액 반환, 잔량보다 큰 반환, 반환 직후 추가.
- 실패 직후 조회/idle/정상 요청에서 상태 및 error 확인.
- 마지막 요청이 scoreboard에서 비교된 뒤 objection을 내리고 timeout을 둔다.

## 제출
버그를 검출한 가장 짧은 요청 순서, 실패 직전 예상 used/limit, 실패 요청, expected/actual 네 출력과 시간을 남긴다. DUT 원인 추정은 먼저 로그 근거로 설명한다. 검출 후 DUT 수정과 회귀는 별도로 진행한다.
