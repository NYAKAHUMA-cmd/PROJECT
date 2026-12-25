.PHONY: help check bootstrap preflight smoke states verdicts passive remote c2 c2-down tunnel space clean
HOST ?=

help:
	@grep -E '^[a-z-]+:' Makefile | sed 's/:.*//' | column -c 80

check:            ## tool gap report, no changes
	./scripts/bootstrap.sh --check

bootstrap:        ## install missing tools
	./scripts/bootstrap.sh

preflight:        ## S0 for HOST=<ip>
	./scripts/preflight.sh $(HOST)

smoke:            ## harness self-test, no target traffic
	bash tests/smoke.sh

states:           ## print the state table
	python3 scripts/state.py states

verdicts:         ## list verdicts
	python3 scripts/verify.py --list

passive:          ## keyless passive recon for HOST=<domain>
	./scripts/passive.sh $(HOST)

remote:           ## run a command on a free Actions runner: HOST= CMD=
	./scripts/remote.sh $(HOST) remote -- $(CMD)

c2:               ## stand up C2: TAG= [OS=linux] [PROTO=http]
	./scripts/c2.sh up $(or $(TAG),default) --os $(or $(OS),linux) --proto $(or $(PROTO),http)

c2-down:          ## tear C2 down: TAG=
	./scripts/c2.sh down $(or $(TAG),default)

tunnel:           ## free inbound HTTPS for PORT=
	./scripts/tunnel.sh start $(PORT)

clean:            ## drop engagement data (keeps harness)
	rm -rf artifacts state verdicts reports engagements/current

space:            ## reclaim disk (caches only)
	./scripts/space.sh
