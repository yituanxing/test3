library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.DVI_Constants.all;

entity tb_vendor is end;
architecture test of tb_vendor is
 signal clk:std_logic:='0';
 signal rst:std_logic:='0';
 signal d:std_logic_vector(7 downto 0):=(others=>'0');
 signal c0,c1:std_logic:='0';
 signal vde:std_logic:='0';
 signal q:std_logic_vector(9 downto 0);
 function decode(x:std_logic_vector(9 downto 0)) return std_logic_vector is
   variable m:std_logic_vector(7 downto 0);
   variable v:std_logic_vector(7 downto 0);
 begin
   if x(9)='1' then m:=not x(7 downto 0);else m:=x(7 downto 0);end if;
   v(0):=m(0);
   for i in 1 to 7 loop
     v(i):=m(i) xor m(i-1) xor (not x(8));
   end loop;
   return v;
 end;
begin
 clk<=not clk after 5 ns;
 uut:entity work.TMDS_Encoder port map(PixelClk=>clk,SerialClk=>clk,aRst=>rst,
  pDataOutRaw=>q,pDataOut=>d,pC0=>c0,pC1=>c1,pVde=>vde);
 process
   variable cnt:integer:=0;
   variable want:std_logic_vector(7 downto 0);
 begin
   for ctl in 0 to 3 loop
     wait until falling_edge(clk);
     vde<='0';c0<='0';c1<='0';
     if ctl=1 or ctl=3 then c0<='1';end if;
     if ctl=2 or ctl=3 then c1<='1';end if;
     for j in 0 to 4 loop wait until rising_edge(clk);wait for 1 ns;end loop;
     case ctl is
       when 0=>assert q=kCtlTkn0 report "bad control 0" severity failure;
       when 1=>assert q=kCtlTkn1 report "bad control 1" severity failure;
       when 2=>assert q=kCtlTkn2 report "bad control 2" severity failure;
       when others=>assert q=kCtlTkn3 report "bad control 3" severity failure;
     end case;
   end loop;
   for k in 0 to 255 loop
     wait until falling_edge(clk);
     want:=std_logic_vector(to_unsigned(k,8));
     d<=want;vde<='1';c0<='0';c1<='0';
     for j in 0 to 5 loop wait until rising_edge(clk);wait for 1 ns;end loop;
     assert decode(q)=want report "vendor TMDS decode mismatch at value " & integer'image(k) severity failure;
     cnt:=cnt+1;
   end loop;
   report "PASS vendor TMDS VHDL 256 values + four control tokens";
   finish;
 end process;
end architecture;
