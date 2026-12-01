# Thin wrapper around the Connect IQ command line tools.
# Usage: make build | make run | make test   (DEVICE=vivoactive5 make run)

SDK_HOME ?= $(shell cat $(HOME)/.Garmin/ConnectIQ/current-sdk.cfg 2>/dev/null)
KEY      ?= $(HOME)/.Garmin/developer_key
DEVICE   ?= fr165
# The simulator uses the PC clock; run it on Brasília time like a real user.
SIM_TZ   ?= America/Sao_Paulo
OUT      := bin/BandejaoUSP-$(DEVICE).prg
MONKEYC  := $(SDK_HOME)/bin/monkeyc -f monkey.jungle -y $(KEY) -d $(DEVICE) -w

.PHONY: build run test simulator clean package

build:
	@mkdir -p bin
	$(MONKEYC) -o $(OUT)

simulator:
	@# -x matches the process name only (-f would also match this very shell line)
	@pgrep -x simulator >/dev/null || (TZ=$(SIM_TZ) setsid nohup $(SDK_HOME)/bin/simulator >/dev/null 2>&1 &)
	@for i in $$(seq 30); do ss -ltn | grep -q ':123[4-9] ' && exit 0; sleep 1; done; echo "Simulator did not start"; exit 1

run: build simulator
	$(SDK_HOME)/bin/monkeydo $(OUT) $(DEVICE)

test: simulator
	@mkdir -p bin
	$(MONKEYC) -t -o bin/test-$(DEVICE).prg
	@# monkeydo exits 1 even when all tests pass, so check the summary line instead
	@$(SDK_HOME)/bin/monkeydo bin/test-$(DEVICE).prg $(DEVICE) -t | tee bin/test.log; grep -q "^PASSED" bin/test.log

# Store package (.iq) for all products in manifest.xml
package:
	@mkdir -p bin
	$(SDK_HOME)/bin/monkeyc -f monkey.jungle -y $(KEY) -e -r -o bin/BandejaoUSP.iq

clean:
	rm -rf bin
