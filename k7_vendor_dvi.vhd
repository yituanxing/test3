library ieee;
use ieee.std_logic_1164.all;
entity k7_vendor_dvi is
port(reset,pixel_clk,serial_clk:in std_logic;
 data_rbg:in std_logic_vector(23 downto 0);
 active_video,hsync,vsync:in std_logic;
 tmds_clk_p,tmds_clk_n:out std_logic;
 tmds_data_p,tmds_data_n:out std_logic_vector(2 downto 0));
end entity;
architecture rtl of k7_vendor_dvi is begin
core: entity work.rgb2dvi
 generic map(kGenerateSerialClk=>false,kClkPrimitive=>"MMCM",kClkRange=>1,kRstActiveHigh=>true)
 port map(TMDS_Clk_p=>tmds_clk_p,TMDS_Clk_n=>tmds_clk_n,
 TMDS_Data_p=>tmds_data_p,TMDS_Data_n=>tmds_data_n,
 aRst=>reset,aRst_n=>'1',vid_pData=>data_rbg,
 vid_pVDE=>active_video,vid_pHSync=>hsync,vid_pVSync=>vsync,
 PixelClk=>pixel_clk,SerialClk=>serial_clk);
end architecture;
