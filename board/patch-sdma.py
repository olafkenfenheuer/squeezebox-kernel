# SDMA: patch-sdma.py ORIG ZIEL
# Das ROM-Skript mcu_2_shp liest nur externen Speicher (Burst-DMA). Liegt der Tonpuffer im internen Speicher, muss
# per_2_shp laufen, wie bei Freescale (int_2_per). Sonst kommt statt Musik lautes Rauschen heraus.
import sys
o,z=sys.argv[1:3]; s=open(o+'/imx-sdma.c').read()
def r(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a); s=s.replace(a,b)
r('''static struct dma_async_tx_descriptor *sdma_prep_dma_cyclic(
''','''static void sdma_iram_chunk(struct gen_pool *pool, struct gen_pool_chunk *chunk,
			    void *data)
{
	dma_addr_t *addr = data;

	if (*addr >= chunk->phys_addr &&
	    *addr - chunk->phys_addr <= chunk->end_addr - chunk->start_addr)
		*addr = 0;
}

static bool sdma_addr_in_iram(struct sdma_engine *sdma, dma_addr_t addr)
{
	if (!sdma->iram_pool || !addr)
		return false;

	gen_pool_for_each_chunk(sdma->iram_pool, sdma_iram_chunk, &addr);
	return !addr;
}

static struct dma_async_tx_descriptor *sdma_prep_dma_cyclic(
''')
i=s.index('static struct dma_async_tx_descriptor *sdma_prep_dma_cyclic(\n'); a='	sdma_config_write(chan, &sdmac->slave_config, direction);\n'
j=s.index(a,i)+len(a)
s=s[:j]+'''
	/*
	 * mcu_2_shp fetches its data with the burst DMA unit, which only
	 * reaches external memory. Internal memory needs another ROM script.
	 */
	if (direction == DMA_MEM_TO_DEV &&
	    sdmac->peripheral_type == IMX_DMATYPE_SSI_SP &&
	    sdma->script_addrs->per_2_shp_addr > 0 &&
	    sdma_addr_in_iram(sdma, dma_addr))
		sdmac->pc_to_device = sdma->script_addrs->per_2_shp_addr;
'''+s[j:]
open(z+'/imx-sdma.c','w').write(s)
