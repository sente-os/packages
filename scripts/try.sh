#!/bin/bash
# Starts each app built, on Haiku or air/OS, and says whether it stays up and
# which C++ library it asks for.
for app in Spotty Calendar Markdown; do
	/boot/system/apps/$app --hidden > /tmp/$app.log 2>&1 &
	pid=$!
	sleep 8
	if kill -0 $pid 2>/dev/null; then echo "$app: runs"; kill $pid
	else echo "$app: stopped"; tail -5 /tmp/$app.log; fi
	objdump -p /boot/system/apps/$app | grep -oE 'GLIBCXX_[0-9.]+|CXXABI_[0-9.]+|GCC_[0-9.]+' | sort -uV | tr '\n' ' '
	echo
done
