using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>
/// Inbyggd demo-ROM tills den riktiga system-ROM:en finns. Handassemblerad
/// 68k-kod: läge 0, en palett och ett diagonalt mönster som rullar en
/// pixel per bildruta, synkat med vblank-avbrottet.
/// </summary>
public static class DemoRom
{
    public const uint FrameBuffer = 0x0010_0000;

    // Offset i ROM står till vänster.
    private static readonly ushort[] Code =
    [
        0x41FA, 0x0074,                         // 08 start:  lea     vbl(pc),a0
        0x21C8, 0x0078,                         // 0C         move.l  a0,$78.w           ; vektor 30 = nivå 6
        0x43F9, 0xFF01, 0x0000,                 // 10         lea     $ff010000,a1       ; video
        0x4251,                                 // 16         clr.w   (a1)               ; läge 0: 320×180
        0x237C, 0x0010, 0x0000, 0x0004,         // 18         move.l  #$100000,4(a1)     ; framebuffer
        0x337C, 0x0001, 0x0002,                 // 20         move.w  #1,2(a1)           ; bitmapplagret på
        0x45E9, 0x1000,                         // 26         lea     $1000(a1),a2       ; paletten
        0x7000,                                 // 2A         moveq   #0,d0
        0x3400,                                 // 2C pal:    move.w  d0,d2
        0xE24A,                                 // 2E         lsr.w   #1,d2
        0xE14A,                                 // 30         lsl.w   #8,d2              ; G = i/2
        0x2200,                                 // 32         move.l  d0,d1
        0x4841,                                 // 34         swap    d1                 ; R = i
        0x3202,                                 // 36         move.w  d2,d1
        0x1200,                                 // 38         move.b  d0,d1
        0x4601,                                 // 3A         not.b   d1                 ; B = 255-i
        0x24C1,                                 // 3C         move.l  d1,(a2)+
        0x5240,                                 // 3E         addq.w  #1,d0
        0xB07C, 0x0100,                         // 40         cmp.w   #256,d0
        0x66E6,                                 // 44         bne.s   pal
        0x23FC, 0x0000, 0x0040, 0xFF00, 0x0014, // 46         move.l  #$40,$ff000014     ; tillåt nivå 6
        0x46FC, 0x2000,                         // 50         move.w  #$2000,sr
        0x4E72, 0x2000,                         // 54 main:   stop    #$2000             ; vänta på vblank
        0x2E39, 0xFF00, 0x0018,                 // 58         move.l  $ff000018,d7       ; bildräknare
        0x207C, 0x0010, 0x0000,                 // 5E         movea.l #$100000,a0
        0x323C, 0x00B3,                         // 64         move.w  #179,d1
        0x303C, 0x013F,                         // 68 yloop:  move.w  #319,d0
        0x1407,                                 // 6C         move.b  d7,d2
        0x10C2,                                 // 6E xloop:  move.b  d2,(a0)+
        0x5202,                                 // 70         addq.b  #1,d2
        0x51C8, 0xFFFA,                         // 72         dbf     d0,xloop
        0x5207,                                 // 76         addq.b  #1,d7
        0x51C9, 0xFFEE,                         // 78         dbf     d1,yloop
        0x60D6,                                 // 7C         bra.s   main
        0x23FC, 0x0000, 0x0040, 0xFF00, 0x0010, // 7E vbl:    move.l  #$40,$ff000010     ; kvittera
        0x4E73,                                 // 88         rte
    ];

    public static byte[] Build()
    {
        var rom = new byte[8 + Code.Length * 2];
        BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(0), 0x0008_0000);           // SSP
        BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(4), MemoryMap.RomBase + 8); // PC
        for (var i = 0; i < Code.Length; i++)
            BinaryPrimitives.WriteUInt16BigEndian(rom.AsSpan(8 + i * 2), Code[i]);
        return rom;
    }
}
