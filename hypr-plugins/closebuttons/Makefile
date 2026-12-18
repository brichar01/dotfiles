PKGS = pixman-1 libdrm hyprland pangocairo libinput libudev wayland-server xkbcommon

closebuttons.so: main.cpp
	$(CXX) -shared -fPIC --no-gnu-unique -std=c++2b -O2 -g $(shell pkg-config --cflags $(PKGS)) main.cpp -o $@

clean:
	rm -f closebuttons.so

.PHONY: clean
