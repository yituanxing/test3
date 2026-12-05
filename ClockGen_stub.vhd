library ieee;
use ieee.std_logic_1164.all;
-- Only for unselected generate branch (kGenerateSerialClk=false in shipped wrapper).
-- Physical clocks are created by the actual Verilog MMCME2_BASE k7_video_clock.
entity ClockGen is
 generic(kClkRange:natural:=1;kClkPrimitive:string:="MMCM");
 port(PixelClkIn:in std_logic; PixelClkOut:out std_logic;
      SerialClk:out std_logic; aRst:in std_logic; aLocked:out std_logic);
end entity;
architecture unused of ClockGen is begin
 PixelClkOut <= PixelClkIn; SerialClk <= PixelClkIn; aLocked <= not aRst;
end architecture;
