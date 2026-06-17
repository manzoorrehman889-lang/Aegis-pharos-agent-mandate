.PHONY: demo test build analyze check-submit

demo:
	npm run demo

test:
	forge test -vv

build:
	forge build

analyze:
	-powershell -ExecutionPolicy Bypass -File scripts/run-slither.ps1

check-submit:
	npm run check:submit
