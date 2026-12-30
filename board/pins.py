# erzeugt board/pins.dtsi aus einem Registerabzug (stock/iomux.txt) und prueft ihn gegen imx25-pinfunc.h
import re,os
B=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/'
t=open(B+'stock/iomux.txt').read()
def words(sec,start):
    s=t.split('== '+sec)[1].split('\n==')[0].split('== ')[0]
    w=re.findall(r'\b[0-9a-f]{8}\b',s); return {start+4*i:int(x,16) for i,x in enumerate(w)}
mux=words('iomux_mux',0); pad=words('iomux_pad',0x22c); inp=words('iomux_input',0x460)
D={}
for l in open(B+'linux-6.18.71/arch/arm/boot/dts/nxp/imx/imx25-pinfunc.h'):
    m=re.match(r'#define (MX25_PAD_\w+)\s+(0x\w+)\s+(0x\w+)\s+(0x\w+)\s+(0x\w+)\s+(0x\w+)',l)
    if m: D[m[1]]=[int(x,16) for x in m.groups()[1:]]
G={
'uart2':'UART2_RXD__UART2_RXD UART2_TXD__UART2_TXD UART2_RTS__UART2_RTS UART2_CTS__UART2_CTS',
'fec':'FEC_TX_CLK__FEC_TX_CLK FEC_RX_DV__FEC_RX_DV FEC_RDATA0__FEC_RDATA0 FEC_RDATA1__FEC_RDATA1 FEC_TDATA0__FEC_TDATA0 FEC_TDATA1__FEC_TDATA1 FEC_TX_EN__FEC_TX_EN FEC_MDC__FEC_MDC FEC_MDIO__FEC_MDIO PWM__GPIO_1_26',
'i2c1':'I2C1_CLK__I2C1_CLK I2C1_DAT__I2C1_DAT',
'i2c2':'GPIO_C__I2C2_SCL GPIO_D__I2C2_SDA UART1_RXD__GPIO_4_22',
'esdhc1':'SD1_CMD__ESDHC1_CMD SD1_CLK__ESDHC1_CLK SD1_DATA0__ESDHC1_DAT0 SD1_DATA1__ESDHC1_DAT1 SD1_DATA2__ESDHC1_DAT2 SD1_DATA3__ESDHC1_DAT3',
'wlan':'D15__GPIO_4_5 CSI_D9__GPIO_4_21',
'kpp':' '.join(f'KPP_{x}{i}__KPP_{x}{i}' for x in('ROW','COL') for i in range(4)),
'buttons':'D12__GPIO_4_8 D13__GPIO_4_7 GPIO_A__GPIO_1_0',
'audio':'CLKO__CLKO CSI_MCLK__AUD6_TXD CSI_VSYNC__AUD6_RXD CSI_HSYNC__AUD6_TXC CSI_PIXCLK__AUD6_TXFS CSI_D3__GPIO_1_28 CSI_D4__GPIO_1_29 GPIO_B__GPIO_1_1',
'lcd':' '.join(f'LD{i}__LD{i}' for i in range(16))+' GPIO_E__LD16 GPIO_F__LD17 HSYNC__HSYNC VSYNC__VSYNC LSCLK__LSCLK OE_ACD__OE_ACD',
'panel':'D9__GPIO_4_11 D10__GPIO_4_10 CSPI1_SS1__GPIO_1_17 POWER_FAIL__GPIO_3_19 CSPI1_MISO__GPIO_1_15 CSPI1_MOSI__GPIO_1_14 CSPI1_SS0__GPIO_1_16',
'bl':'CONTRAST__CONTRAST D11__GPIO_4_9'}
o=[];bad=n=0
for g,l in G.items():
    o.append(f'\tpinctrl_{g}: {g}grp {{\n\t\tfsl,pins = <')
    for p in l.split():
        k='MX25_PAD_'+p; m,c,i,mode,iv=D[k]; v=pad.get(c,0); live=mux[m]; n+=1
        e=[]
        if (live&7)!=(mode&7): e.append(f'mux live={live&7} soll={mode}')
        if i and inp.get(i)!=iv: e.append(f'input {i:#x} live={inp.get(i)} soll={iv}')
        if e: bad+=1; print('ABWEICHUNG',p,'; '.join(e))
        if (live|mode)&0x10: v|=0x40000000
        o.append(f'\t\t\t{k:<44}{v:#x}')
    o.append('\t\t>;\n\t};\n')
open(B+'board/pins.dtsi','w').write('&iomuxc {\n'+'\n'.join(o)+'};\n')
print(n,'Pins,',bad,'Abweichungen')
