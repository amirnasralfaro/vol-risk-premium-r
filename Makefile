# Full pipeline: `make all`. Each step only reruns when its inputs change.

.PHONY: all data forecasts test report refresh clean

all: test report

data: data/market_data.csv
forecasts: output/garch_forecasts.csv

# The data snapshot is committed and only rebuilt when missing, so a fresh
# clone reproduces the published numbers. `make refresh` re-downloads it.
data/market_data.csv:
	Rscript scripts/01_download_data.R

output/garch_forecasts.csv: data/market_data.csv scripts/02_garch_forecasts.R R/garch.R R/config.R
	Rscript scripts/02_garch_forecasts.R

test:
	Rscript -e 'testthat::test_dir("tests/testthat", stop_on_failure = TRUE)'

report: report.html
report.html report.md: report.qmd output/garch_forecasts.csv $(wildcard R/*.R)
	quarto render report.qmd

refresh:
	rm -f data/market_data.csv
	$(MAKE) all

clean:
	rm -rf report.html report.md figures report_files .quarto
