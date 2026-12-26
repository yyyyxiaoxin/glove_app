#include "../batteryreading.h"
#include <cassert>

int main()
{
    BatteryReading left, right, glass;
    left.update(3835);
    right.update(3938);
    assert(left.percent == 59 && right.percent == 74);
    for (int i = 0; i < 60; ++i) {
        left.update(i % 2 ? 3860 : 3810);
        assert(left.percent == 59);
    }
    left.update(4304);
    assert(!left.charging);
    left.update(3835);
    assert(left.percent == 59);
    for (auto *reading : {&left, &glass}) {
        bool smooth = reading == &left;
        reading->update(4304, smooth);
        reading->update(4304, smooth);
        assert(reading->charging && reading->mv == 4304);
        reading->update(4195, smooth);
        assert(reading->charging);
        reading->update(4174, smooth);
        reading->update(4174, smooth);
        assert(!reading->charging && reading->mv == 4174);
        reading->update(4550, smooth);
        assert(!reading->charging && reading->percent == -1);
    }
    assert(!right.charging && right.percent == 74);
    for (int i = 0; i < 40; ++i) right.update(3500);
    assert(right.percent <= 11);
}
