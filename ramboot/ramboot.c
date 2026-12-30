/* Startet einen Kernel aus dem RAM (kexec-Ersatz fuer 2.6.26.8-rt16 im Squeezebox Radio).
 * Ohne Kernelquellen gebaut: Aufbau von struct module aus dem Original-ar6000.ko abgeleitet,
 * Funktionsadressen aus /proc/kallsyms (start.sh prueft sie vor dem Laden).
 * Ohne -DGO: nur kopieren und pruefen, dann -EAGAIN -> Modul bleibt nicht geladen. */
typedef unsigned int u32;
#define GFP_KERNEL 0xd0u
#define ORDER 10
extern int printk(const char *f, ...);
extern const u32 payload[], payload_end[], stub[], stub_end[];
#define FN(a, t) ((t)(a))
#define V2P(v) ((v) - 0xc0000000u + 0x80000000u)

int init_module(void) {
	u32 v = FN(A_get_free_pages, u32 (*)(u32, u32))(GFP_KERNEL, ORDER), i, n = payload_end - payload, bad = 0;
	u32 *d;
	if (!v) { printk("ramboot: kein 4-MB-Block frei\n"); return -12; }
	printk("ramboot: Block phys %08x, Nutzlast %u Byte\n", V2P(v), n * 4);
	if (V2P(v) < 0x80800000u || n * 4 + 4096 > (4096u << ORDER)) {
		printk("ramboot: Block ungeeignet\n");
		FN(A_free_pages, void (*)(u32, u32))(v, ORDER);
		return -12;
	}
	d = (u32 *)v;
	for (i = 0; i < (u32)(stub_end - stub); i++) d[i] = stub[i];
	for (i = 0; i < n; i++) d[1024 + i] = payload[i];
	for (i = 0; i < n; i++) bad += ((volatile u32 *)d)[1024 + i] != payload[i];
	printk("ramboot: kopiert, Fehler %u, magic %08x\n", bad, d[1024 + 9]);
#ifdef GO
	if (!bad) {
		u32 c;
		__asm__ volatile("mrs %0, cpsr\n orr %0, %0, #0xc0\n msr cpsr_c, %0" : "=r"(c) : : "memory");
		FN(A_proc_fin, void (*)(void))();
		FN(A_setup_mm, void (*)(int))(0);
		FN(A_cpu_reset, void (*)(u32))(V2P(v));
	}
#endif
	FN(A_free_pages, void (*)(u32, u32))(v, ORDER);
	return -11;
}

__asm__(
".section .rodata\n .align 5\n .global stub\nstub:\n"
"	ldr r3, =0x7801c000\n	ldr r2, =0x42555453\n	str r2, [r3]\n" /* Lebenszeichen 'STUB' */
"	mov r0, #0\n	mvn r1, #0\n	mov r2, #0\n"
"	adr r3, stub\n	add r3, r3, #4096\n	mov pc, r3\n	.ltorg\n .global stub_end\nstub_end:\n"
" .align 5\n .global payload\npayload:\n .incbin \"payload.bin\"\n .align 2\n .global payload_end\npayload_end:\n");

__attribute__((section(".modinfo"), used)) static const char vm[] = "vermagic=2.6.26.8-rt16 preempt mod_unload modversions ARMv5 ";
__attribute__((section(".modinfo"), used)) static const char dep[] = "depends=";
__attribute__((section(".modinfo"), used)) static const char lic[] = "license=GPL";
struct ver { u32 crc; char name[60]; };
__attribute__((section("__versions"), used)) static const struct ver vers[] = {
	{ 0x98b84c68, "struct_module" }, { 0xdd132261, "printk" } };
struct mod { u32 state, l1, l2; char name[60]; u32 pad[(0xcc - 72) / 4]; int (*init)(void); u32 pad2[(0x160 - 0xd0) / 4]; };
_Static_assert(__builtin_offsetof(struct mod, init) == 0xcc && sizeof(struct mod) == 0x160, "layout");
__attribute__((section(".gnu.linkonce.this_module"), used, aligned(32))) struct mod __this_module = { .name = "ramboot", .init = init_module };
