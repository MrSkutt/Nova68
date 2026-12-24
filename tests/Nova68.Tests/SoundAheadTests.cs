using Nova68.Host;

namespace Nova68.Tests;

/// <summary>How much sound waits for the sound card: more when it was nearly not enough, less again when it is calm.</summary>
public class SoundAheadTests
{
    [Fact]
    public void One_more_frame_is_kept_when_the_sound_nearly_ran_out_and_given_back_when_it_is_calm()
    {
        var ahead = new SoundAhead();
        for (var t = 1.0; t < 10; t += 1 / 60.0) ahead.Saw(2.1, t);
        Assert.Equal(3, ahead.Frames);
        ahead.Saw(0.2, 10);
        Assert.Equal(4, ahead.Frames);
        ahead.Saw(0.1, 10.01);                                      // the same moment is not counted twice
        Assert.Equal(4, ahead.Frames);
        ahead.Saw(0, 20);
        ahead.Saw(0, 30);
        Assert.Equal(SoundAhead.Most, ahead.Frames);
        for (var t = 31.0; t < 30 + 2 * SoundAhead.Calm + 5; t += 0.5) ahead.Saw(3, t);
        Assert.Equal(3, ahead.Frames);
    }

    [Fact]
    public void A_clock_that_begins_again_does_not_confuse_it()
    {
        var ahead = new SoundAhead();
        ahead.Saw(0, 500);
        ahead.Restart();
        ahead.Saw(3, 1);
        Assert.Equal(4, ahead.Frames);
        ahead.Saw(3, 2 + SoundAhead.Calm);
        Assert.Equal(3, ahead.Frames);
    }
}
