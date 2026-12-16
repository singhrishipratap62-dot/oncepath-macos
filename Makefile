PYTHON ?= python3
.PHONY: check regenerate next setup app test
check:
	$(PYTHON) scripts/plan.py --check
	$(PYTHON) scripts/schedule.py --check
	$(PYTHON) scripts/verify.py
	$(PYTHON) -m unittest discover -s Tests -p 'test_*.py'
	sh -n scripts/swift-test.sh
	git diff --check
regenerate:
	$(PYTHON) scripts/plan.py
	$(PYTHON) scripts/schedule.py
next:
	$(PYTHON) scripts/verify.py --next
setup:
	sh scripts/setup.sh
app:
	sh scripts/bundle.sh
test:
	sh scripts/swift-test.sh
