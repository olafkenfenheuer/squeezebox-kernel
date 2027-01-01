# Flash: patch-nand.py ORIG ZIEL
# Schreibsperre fuer Tests (mxc_nand.readonly=1): alle Zugriffe laufen durch mxcnd_do_exec_op, dort werden
# Loeschen und Programmieren abgewiesen; zusaetzlich bleibt die Sperre im Controller zu.
import sys
o,z=sys.argv[1:3]; f='mxc_nand.c'; s=open(f'{o}/{f}').read()
def e(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a); s=s.replace(a,b)
e('''#define DRIVER_NAME "mxc_nand"
''','''#define DRIVER_NAME "mxc_nand"

static bool readonly;
module_param(readonly, bool, 0444);
MODULE_PARM_DESC(readonly, "Reject all program and erase commands");
''')
e('''	writew(0xffff, NFC_V21_UNLOCKEND_BLKADDR3);

	/* Unlock Block Command for given address range */
	writew(0x4, NFC_V1_V2_WRPROT);
''','''	writew(0xffff, NFC_V21_UNLOCKEND_BLKADDR3);

	/* Unlock Block Command for given address range, or lock all blocks */
	writew(readonly ? 0x2 : 0x4, NFC_V1_V2_WRPROT);
''')
e('''	bool readid = false;
	bool statusreq = false;

	for (i = 0; i < op->ninstrs; i++) {
''','''	bool readid = false;
	bool statusreq = false;

	for (i = 0; readonly && i < op->ninstrs; i++) {
		instr = &op->instrs[i];
		if (instr->type == NAND_OP_DATA_OUT_INSTR)
			return -EROFS;
		if (instr->type != NAND_OP_CMD_INSTR)
			continue;
		switch (instr->ctx.cmd.opcode) {
		case NAND_CMD_ERASE1:
		case NAND_CMD_ERASE2:
		case NAND_CMD_SEQIN:
		case NAND_CMD_RNDIN:
		case NAND_CMD_PAGEPROG:
		case NAND_CMD_CACHEDPROG:
			return -EROFS;
		}
	}

	for (i = 0; i < op->ninstrs; i++) {
''')
open(f'{z}/{f}','w').write(s)
