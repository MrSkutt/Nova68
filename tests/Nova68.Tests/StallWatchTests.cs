using Nova68.Host;

namespace Nova68.Tests;

public class StallWatchTests
{
    [Fact]
    public void A_queue_that_is_played_is_well_and_one_left_unplayed_for_half_a_second_is_stalled()
    {
        var w = new StallWatch();
        double t = 0;
        // played: each frame a little less than was pushed is waiting
        for (var f = 0; f < 120; f++, t += 1 / 60.0)
        {
            Assert.False(w.Stalled(1600, t));
            w.Pushed(3200);
        }
        // the sound card gone: pushes go on, nothing is played
        var queued = 3200;
        var stalledAt = -1.0;
        for (var f = 0; f < 60; f++, t += 1 / 60.0)
        {
            if (w.Stalled(queued, t)) { stalledAt = t; break; }
            if (queued < 9600) queued += 1600;
            w.Pushed(queued);
        }
        Assert.InRange(stalledAt - 2, 0.49, 0.55);
        // a sound card that plays in large pieces, now and then: well
        w.Reset();
        for (var f = 0; f < 120; f++, t += 1 / 60.0)
        {
            var played = f % 6 == 5 ? 4000 : 0;
            Assert.False(w.Stalled(Math.Max(0, 4000 - played), t));
            w.Pushed(4000);
        }
        // nothing waiting is never stalled
        w.Reset();
        for (var f = 0; f < 120; f++, t += 1 / 60.0) Assert.False(w.Stalled(0, t));
    }
}
