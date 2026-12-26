#pragma once
#include <algorithm>
#include <cmath>

inline int batteryPercent(int mv)
{
    if (mv < 2500 || mv > 4200) return -1;
    constexpr int curve[] = {3000, 3500, 3620, 3690, 3740, 3790, 3840, 3910, 3980, 4090, 4200};
    if (mv <= curve[0]) return 0;
    for (int i = 1; i <= 10; ++i) {
        if (mv <= curve[i]) {
            const int span = curve[i] - curve[i-1];
            return (i-1)*10 + ((mv-curve[i-1])*10 + span/2)/span;
        }
    }
    return 100;
}

struct BatteryReading {
    int mv = -1;
    int percent = -1;
    bool charging = false;
    int consecutive = 0;
    int previous = -1, older = -1;
    double filtered = 0;

    // Existing packets contain voltage only. Debounce both edges independently
    // of the slower discharge filter so plug changes do not contaminate it.
    void update(int raw, bool smooth = true)
    {
        if (raw < 2500 || raw > 4400) {
            *this = {};
            mv = raw;
            return;
        }
        const bool transition = charging ? raw <= 4180 : raw > 4200;
        consecutive = transition ? consecutive + 1 : 0;
        if (consecutive == 2) {
            const bool entering = !charging;
            *this = {};
            charging = entering;
        }
        if (charging || raw > 4200 || !smooth) {
            mv = raw;
            percent = -1;
            return;
        }
        if (previous < 0) {
            previous = older = raw;
            filtered = raw;
        }
        const int median = std::clamp(raw, std::min(previous, older), std::max(previous, older));
        older = previous;
        previous = raw;
        filtered += (median - filtered) * 0.2;
        mv = int(std::lround(filtered));
        const int next = batteryPercent(mv);
        if (percent < 0 || std::abs(next - percent) >= 2 || next == 0 || next == 100)
            percent = next;
    }
};
