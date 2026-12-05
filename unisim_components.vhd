library ieee;
use ieee.std_logic_1164.all;
-- SIMULATION/ANALYSIS CONTRACT ONLY, NOT Xilinx UNISIM IMPLEMENTATION.
package VComponents is
  component OBUFDS is
    generic(IOSTANDARD:string:="DEFAULT");
    port(O:out std_logic; OB:out std_logic; I:in std_logic);
  end component;
  component OSERDESE2 is
    generic(
      DATA_RATE_OQ:string:="DDR"; DATA_RATE_TQ:string:="SDR";
      DATA_WIDTH:integer:=10; TRISTATE_WIDTH:integer:=1;
      TBYTE_CTL:string:="FALSE"; TBYTE_SRC:string:="FALSE";
      SERDES_MODE:string:="MASTER"
    );
    port(
      OFB,OQ,SHIFTOUT1,SHIFTOUT2,TBYTEOUT,TFB,TQ:out std_logic;
      CLK,CLKDIV:in std_logic;
      D1,D2,D3,D4,D5,D6,D7,D8:in std_logic;
      OCE,RST,SHIFTIN1,SHIFTIN2:in std_logic;
      T1,T2,T3,T4,TBYTEIN,TCE:in std_logic
    );
  end component;
end package;
