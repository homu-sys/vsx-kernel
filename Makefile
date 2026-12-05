.PHONY: bt-install help

bt-install:
	./install-vsx-kernel.sh --bt-install --bootloader-only

help:
	@printf '%s\n' 'Targets:' '  bt-install  Write/update the bootloader entry for the installed kernel'
