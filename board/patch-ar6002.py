# Traegt AR6002-Unterstuetzung in ath6kl ein. Aufruf: patch-ar6002.py ORIG ZIEL
import sys
src,dst=sys.argv[1:3]
def ed(f,*rs):
    s=open(f'{src}/{f}').read()
    for a,b in rs:
        assert s.count(a)==1,(f,s.count(a),a)
        s=s.replace(a,b)
    open(f'{dst}/{f}','w').write(s)
ed('bmi.h',('#define TARGET_TYPE_AR6003      3','#define TARGET_TYPE_AR6002      2\n#define TARGET_TYPE_AR6003      3'))
ed('target.h',
 ('#define AR6003_BOARD_DATA_SZ\t\t1024','#define AR6002_BOARD_DATA_SZ\t\t768\n\n#define AR6003_BOARD_DATA_SZ\t\t1024'),
 ('#define ATH6KL_AR6003_HI_START_ADDR ','#define ATH6KL_AR6002_HI_START_ADDR           0x00500400\n#define ATH6KL_AR6003_HI_START_ADDR '),
 ('#define HI_OPTION_MAC_ADDR_METHOD_SHIFT','#define HI_OPTION_TIMER_WAR\t0x01\n\n#define HI_OPTION_MAC_ADDR_METHOD_SHIFT'),
 ('#define AR6003_VTOP(vaddr) ','#define AR6002_VTOP(vaddr) ((vaddr) & 0x001fffff)\n#define AR6003_VTOP(vaddr) '),
 ('''	(((target_type) == TARGET_TYPE_AR6003) ? AR6003_VTOP(vaddr) : \\
	(((target_type) == TARGET_TYPE_AR6004) ? AR6004_VTOP(vaddr) : 0))''',
  '''	(((target_type) == TARGET_TYPE_AR6002) ? AR6002_VTOP(vaddr) : \\
	(((target_type) == TARGET_TYPE_AR6003) ? AR6003_VTOP(vaddr) : \\
	(((target_type) == TARGET_TYPE_AR6004) ? AR6004_VTOP(vaddr) : 0)))'''))
ed('core.h',
 ('static inline u32 ath6kl_get_hi_item_addr(','''/* AR6002 firmware has only the command id in front of a message */
static inline unsigned int ath6kl_wmi_cmd_hdr_len(struct ath6kl *ar)
{
	return ar->target_type == TARGET_TYPE_AR6002 ? 2 :
	       sizeof(struct wmi_cmd_hdr);
}

/* rssi and info only, no sequence, meta or interface fields */
static inline unsigned int ath6kl_wmi_data_hdr_len(struct ath6kl *ar)
{
	return ar->target_type == TARGET_TYPE_AR6002 ? 2 :
	       sizeof(struct wmi_data_hdr);
}

static inline u32 ath6kl_get_hi_item_addr('''),
 ('/* AR6003 1.0 definitions */','''/* AR6002 2.0 definitions */
#define AR6002_HW_2_0_VERSION			0x20000188
#define AR6002_HW_2_0_FW_DIR			"ath6k/AR6002/hw2.0"
#define AR6002_HW_2_0_FIRMWARE_FILE		"athwlan.bin"
#define AR6002_HW_2_0_PATCH_FILE		"data.patch.bin"
#define AR6002_HW_2_0_BOARD_DATA_FILE		AR6002_HW_2_0_FW_DIR "/bdata.bin"

/* AR6003 1.0 definitions */'''),
 ('	if (ar->target_type == TARGET_TYPE_AR6003)\n		addr = ATH6KL_AR6003','	if (ar->target_type == TARGET_TYPE_AR6002)\n		addr = ATH6KL_AR6002_HI_START_ADDR + item_offset;\n	else if (ar->target_type == TARGET_TYPE_AR6003)\n		addr = ATH6KL_AR6003'))
ed('sdio.c',
 ('	{SDIO_DEVICE(SDIO_VENDOR_ID_ATHEROS, SDIO_DEVICE_ID_ATHEROS_AR6003_00)},','	{SDIO_DEVICE(SDIO_VENDOR_ID_ATHEROS, 0x0200)}, /* AR6002 */\n	{SDIO_DEVICE(SDIO_VENDOR_ID_ATHEROS, 0x0201)}, /* AR6002 */\n	{SDIO_DEVICE(SDIO_VENDOR_ID_ATHEROS, SDIO_DEVICE_ID_ATHEROS_AR6003_00)},'),
 ('MODULE_FIRMWARE(AR6003_HW_2_0_FW_DIR "/" AR6003_HW_2_0_OTP_FILE);','MODULE_FIRMWARE(AR6002_HW_2_0_FW_DIR "/" AR6002_HW_2_0_FIRMWARE_FILE);\nMODULE_FIRMWARE(AR6002_HW_2_0_FW_DIR "/" AR6002_HW_2_0_PATCH_FILE);\nMODULE_FIRMWARE(AR6002_HW_2_0_BOARD_DATA_FILE);\nMODULE_FIRMWARE(AR6003_HW_2_0_FW_DIR "/" AR6003_HW_2_0_OTP_FILE);'))
ed('wmi.h',('struct wmi_bss_info_hdr2 {','''/* AR6002 */
struct wmi_bss_info_hdr1 {
	__le16 ch;
	u8 frame_type;
	u8 snr;
	__le16 rssi;
	u8 bssid[ETH_ALEN];
	__le32 ie_mask;
} __packed;

struct wmi_bss_info_hdr2 {'''),('struct wmi_ready_event_2 {','''/* AR6002 firmware sends only one version field */
struct wmi_ready_event_1 {
	__le32 version;
	u8 mac_addr[ETH_ALEN];
	u8 phy_cap;
} __packed;

struct wmi_ready_event_2 {'''))
ed('wmi.c',
 ('static int ath6kl_wmi_sync_point(struct wmi *wmi, u8 if_idx);\n','''static int ath6kl_wmi_sync_point(struct wmi *wmi, u8 if_idx);

/* AR6002 firmware numbers auth modes and ciphers instead of using bits */
static u8 ath6kl_ar6002_auth(u8 auth)
{
	switch (auth) {
	case WPA_PSK_AUTH:
		return 3;
	case WPA2_PSK_AUTH:
		return 5;
	case WPA_AUTH_CCKM:
		return 6;
	case WPA2_AUTH_CCKM:
		return 7;
	default:
		return auth;
	}
}

static u8 ath6kl_ar6002_crypt(u8 crypt)
{
	switch (crypt) {
	case TKIP_CRYPT:
		return 3;
	case AES_CRYPT:
		return 4;
	default:
		return crypt;
	}
}

/* ... and does not know the last fields of these commands */
static void ath6kl_wmi_fixup_ar6002(struct sk_buff *skb, enum wmi_cmd_id id)
{
	struct wmi_add_cipher_key_cmd *key = (void *)skb->data;
	struct wmi_connect_cmd *cc = (void *)skb->data;

	switch (id) {
	case WMI_CONNECT_CMDID:
		cc->auth_mode = ath6kl_ar6002_auth(cc->auth_mode);
		cc->prwise_crypto_type =
			ath6kl_ar6002_crypt(cc->prwise_crypto_type);
		cc->grp_crypto_type = ath6kl_ar6002_crypt(cc->grp_crypto_type);
		skb_trim(skb, offsetof(struct wmi_connect_cmd, nw_subtype));
		break;
	case WMI_ADD_CIPHER_KEY_CMDID:
		key->key_type = ath6kl_ar6002_crypt(key->key_type);
		skb_trim(skb, offsetof(struct wmi_add_cipher_key_cmd,
				       key_mac_addr));
		break;
	case WMI_CREATE_PSTREAM_CMDID:
		skb_trim(skb, offsetof(struct wmi_create_pstream_cmd,
				       nominal_phy));
		break;
	case WMI_SET_POWER_PARAMS_CMDID:
		skb_trim(skb, offsetof(struct wmi_power_params_cmd,
				       tx_wakeup_policy));
		break;
	case WMI_SET_LPREAMBLE_CMDID:
		skb_trim(skb, offsetof(struct wmi_set_lpreamble_cmd,
				       preamble_policy));
		break;
	default:
		break;
	}
}
'''),
 ('	skb_push(skb, sizeof(struct wmi_data_hdr));\n\n	data_hdr = (struct wmi_data_hdr *)skb->data;\n','''	if (wmi->parent_dev->target_type == TARGET_TYPE_AR6002) {
		skb_push(skb, 2);
		skb->data[0] = 0;
		skb->data[1] = msg_type << WMI_DATA_HDR_MSG_TYPE_SHIFT;
		return 0;
	}

	skb_push(skb, sizeof(struct wmi_data_hdr));

	data_hdr = (struct wmi_data_hdr *)skb->data;
'''),
 ('	meta_size = ((le16_to_cpu(data_hdr->info2) >> WMI_DATA_HDR_META_SHIFT) &\n		     WMI_DATA_HDR_META_MASK) ? WMI_MAX_TX_META_SZ : 0;\n','''	if (wmi->parent_dev->target_type == TARGET_TYPE_AR6002)
		meta_size = 0;
	else
		meta_size = ((le16_to_cpu(data_hdr->info2) >>
			      WMI_DATA_HDR_META_SHIFT) &
			     WMI_DATA_HDR_META_MASK) ? WMI_MAX_TX_META_SZ : 0;
'''),
 ('							 sizeof(struct\n								wmi_data_hdr) +\n							 meta_size + hdr_size);','''				ath6kl_wmi_data_hdr_len(wmi->parent_dev) +
				meta_size + hdr_size);'''),
 ('	skb_push(skb, sizeof(struct wmi_data_hdr));\n\n	data_hdr = (struct wmi_data_hdr *) skb->data;\n	data_hdr->info = SYNC_MSGTYPE << WMI_DATA_HDR_MSG_TYPE_SHIFT;\n	data_hdr->info3 = cpu_to_le16(if_idx & WMI_DATA_HDR_IF_IDX_MASK);\n','''	skb_push(skb, ath6kl_wmi_data_hdr_len(wmi->parent_dev));

	data_hdr = (struct wmi_data_hdr *) skb->data;
	data_hdr->rssi = 0;
	data_hdr->info = SYNC_MSGTYPE << WMI_DATA_HDR_MSG_TYPE_SHIFT;
	if (wmi->parent_dev->target_type != TARGET_TYPE_AR6002)
		data_hdr->info3 = cpu_to_le16(if_idx &
					      WMI_DATA_HDR_IF_IDX_MASK);
'''),
 ('	if (len <= sizeof(struct wmi_bss_info_hdr2))\n		return -EINVAL;\n','''	if (ar->target_type == TARGET_TYPE_AR6002) {
		struct wmi_bss_info_hdr1 h1;
		struct wmi_bss_info_hdr2 h2;
		int d = sizeof(h1) - sizeof(h2);

		if (len <= sizeof(h1))
			return -EINVAL;

		/* rewrite the header in place */
		memcpy(&h1, datap, sizeof(h1));
		h2.ch = h1.ch;
		h2.frame_type = h1.frame_type;
		h2.snr = h1.snr;
		memcpy(h2.bssid, h1.bssid, ETH_ALEN);
		h2.ie_mask = 0;
		datap += d;
		len -= d;
		memcpy(datap, &h2, sizeof(h2));
	}

	if (len <= sizeof(struct wmi_bss_info_hdr2))
		return -EINVAL;
'''),
 ('	if ((sync_flag == SYNC_BEFORE_WMIFLAG) ||\n','''	if (wmi->parent_dev->target_type == TARGET_TYPE_AR6002)
		ath6kl_wmi_fixup_ar6002(skb, cmd_id);

	if ((sync_flag == SYNC_BEFORE_WMIFLAG) ||
'''),
 ('	struct wmi_ready_event_2 *ev = (struct wmi_ready_event_2 *) datap;\n','''	struct wmi_ready_event_2 *ev = (struct wmi_ready_event_2 *) datap;
	struct ath6kl *ar = wmi->parent_dev;

	ath6kl_dbg_dump(ATH6KL_DBG_BOOT, "wmi ready", "ready ", datap, len);

	if (ar->target_type == TARGET_TYPE_AR6002 &&
	    len >= sizeof(struct wmi_ready_event_1) &&
	    len < sizeof(struct wmi_ready_event_2)) {
		struct wmi_ready_event_1 *ev1 = (void *)datap;

		ath6kl_ready_event(ar, ev1->mac_addr,
				   le32_to_cpu(ev1->version),
				   ATH6KL_ABI_VERSION, ev1->phy_cap);
		return 0;
	}
'''),
 ('	skb_push(skb, sizeof(struct wmi_cmd_hdr));\n\n	cmd_hdr = (struct wmi_cmd_hdr *) skb->data;\n	cmd_hdr->cmd_id = cpu_to_le16(cmd_id);\n	info1 = if_idx & WMI_CMD_HDR_IF_ID_MASK;\n	cmd_hdr->info1 = cpu_to_le16(info1);\n',
  '''	skb_push(skb, ath6kl_wmi_cmd_hdr_len(wmi->parent_dev));

	cmd_hdr = (struct wmi_cmd_hdr *) skb->data;
	cmd_hdr->cmd_id = cpu_to_le16(cmd_id);
	if (wmi->parent_dev->target_type != TARGET_TYPE_AR6002) {
		info1 = if_idx & WMI_CMD_HDR_IF_ID_MASK;
		cmd_hdr->info1 = cpu_to_le16(info1);
	}
'''),
 ('	if_idx = le16_to_cpu(cmd->info1) & WMI_CMD_HDR_IF_ID_MASK;\n\n	skb_pull(skb, sizeof(struct wmi_cmd_hdr));',
  '''	if (wmi->parent_dev->target_type == TARGET_TYPE_AR6002)
		if_idx = 0;
	else
		if_idx = le16_to_cpu(cmd->info1) & WMI_CMD_HDR_IF_ID_MASK;

	skb_pull(skb, ath6kl_wmi_cmd_hdr_len(wmi->parent_dev));'''),
 ('	if (skb->len < sizeof(struct wmi_cmd_hdr)) {','	if (skb->len < ath6kl_wmi_cmd_hdr_len(wmi->parent_dev)) {'))
ed('txrx.c',
 ('			if_idx = wmi_data_hdr_get_if_idx(\n				(struct wmi_data_hdr *) packet->buf);\n','			if_idx = ar->target_type == TARGET_TYPE_AR6002 ? 0 :\n				 wmi_data_hdr_get_if_idx(\n				(struct wmi_data_hdr *) packet->buf);\n'),
 ('	} else {\n		if_idx =\n		wmi_data_hdr_get_if_idx((struct wmi_data_hdr *) skb->data);\n','''	} else {
		if (ar->target_type == TARGET_TYPE_AR6002 && skb->len >= 2) {
			/*
			 * Extend the two byte header to the common layout,
			 * the pulled HTC header leaves enough room.
			 */
			u8 rssi = skb->data[0], info = skb->data[1];

			dhdr = skb_push(skb, sizeof(*dhdr) - 2);
			memset(dhdr, 0, sizeof(*dhdr));
			dhdr->rssi = rssi;
			dhdr->info = info;
		}
		if_idx =
		wmi_data_hdr_get_if_idx((struct wmi_data_hdr *) skb->data);
'''),
 ('			if_idx = wmi_cmd_hdr_get_if_idx(\n				(struct wmi_cmd_hdr *) packet->buf);\n','			if_idx = ar->target_type == TARGET_TYPE_AR6002 ? 0 :\n				 wmi_cmd_hdr_get_if_idx(\n				(struct wmi_cmd_hdr *) packet->buf);\n'))
ed('core.c',
 ('	vfree(ar->fw);','	kvfree(ar->fw);	/* vmalloc or kmemdup, depending on the firmware format */'),
 ('module_param(debug_mask, uint, 0644);','module_param(debug_mask, uint, 0644);\nmodule_param_named(mac, ath6kl_ar6002_mac, charp, 0444);\nMODULE_PARM_DESC(mac, "MAC address for AR6002, replaces the one in the board data");'),
 ('unsigned int debug_mask;','unsigned int debug_mask;\nstatic char *ath6kl_ar6002_mac;'),
 ('	/* Indicate that WMI is enabled (although not ready yet) */','''	if (ar->target_type == TARGET_TYPE_AR6002) {
		__set_bit(ATH6KL_FW_CAPABILITY_NO_IP_CHECKSUM,
			  ar->fw_capabilities);
		if (ath6kl_ar6002_mac)
			ath6kl_ar6002_set_mac(ar, ath6kl_ar6002_mac);
	}

	/* Indicate that WMI is enabled (although not ready yet) */'''),
 ('int ath6kl_core_init(struct ath6kl *ar, enum ath6kl_htc_type htc_type)\n{','''/* put the MAC address into the board data and correct its checksum */
static void ath6kl_ar6002_set_mac(struct ath6kl *ar, const char *str)
{
	u8 mac[ETH_ALEN];
	u16 sum = 0xffff;
	int i;

	if (!mac_pton(str, mac) || !is_valid_ether_addr(mac) ||
	    ar->fw_board_len < AR6002_BOARD_DATA_SZ) {
		ath6kl_warn("ignoring MAC address parameter\\n");
		return;
	}

	memcpy(ar->fw_board + 0x0a, mac, ETH_ALEN);
	put_unaligned_le16(0, ar->fw_board + 4);
	for (i = 0; i < AR6002_BOARD_DATA_SZ; i += 2)
		sum ^= get_unaligned_le16(ar->fw_board + i);
	put_unaligned_le16(sum, ar->fw_board + 4);
}

int ath6kl_core_init(struct ath6kl *ar, enum ath6kl_htc_type htc_type)
{'''),
 ('#include <linux/moduleparam.h>','#include <linux/moduleparam.h>\n#include <linux/unaligned.h>'))
ed('init.c',
 ('	ret = ath6kl_wmi_set_rx_frame_format_cmd(ar->wmi, idx,\n						 ar->rx_meta_ver, 0, 0);\n','''	ret = 0;
	if (ar->target_type != TARGET_TYPE_AR6002)
		ret = ath6kl_wmi_set_rx_frame_format_cmd(ar->wmi, idx,
							 ar->rx_meta_ver, 0, 0);
'''),
 ('static const struct ath6kl_hw hw_list[] = {\n','''static const struct ath6kl_hw hw_list[] = {
	{
		.id				= AR6002_HW_2_0_VERSION,
		.name				= "ar6002 hw 2.0",
		.dataset_patch_addr		= 0x52d8bc,
		.app_load_addr			= 0x502400,

		.fw = {
			.dir		= AR6002_HW_2_0_FW_DIR,
			.fw		= AR6002_HW_2_0_FIRMWARE_FILE,
			.patch		= AR6002_HW_2_0_PATCH_FILE,
		},

		.fw_board		= AR6002_HW_2_0_BOARD_DATA_FILE,
		.fw_default_board	= AR6002_HW_2_0_BOARD_DATA_FILE,
	},
'''),
 ('	/* set the firmware mode to STA/IBSS/AP */\n	param = 0;\n','''	/*
	 * AR6002 firmware is station only and predates the mode bits, the
	 * extended board data and the uart/refclk settings.
	 */
	if (ar->target_type == TARGET_TYPE_AR6002) {
		if (ath6kl_bmi_read_hi32(ar, hi_option_flag, &param) ||
		    ath6kl_bmi_write_hi32(ar, hi_option_flag,
					  param | HI_OPTION_TIMER_WAR))
			return -EIO;

		return ath6kl_set_htc_params(ar, MBOX_YIELD_LIMIT, 0);
	}

	/* set the firmware mode to STA/IBSS/AP */
	param = 0;
'''),
 ('''	/* determine where in target ram to write extended board data */
	ret = ath6kl_bmi_read_hi32(ar, hi_board_ext_data, &board_ext_address);
	if (ret) {''','''	if (board_address == 0) {
		ath6kl_err("No board data address from target\\n");
		return -EINVAL;
	}

	/* determine where in target ram to write extended board data */
	board_ext_address = 0;
	ret = 0;
	if (ar->target_type != TARGET_TYPE_AR6002)
		ret = ath6kl_bmi_read_hi32(ar, hi_board_ext_data,
					   &board_ext_address);
	if (ret) {'''),
 ('	switch (ar->target_type) {\n	case TARGET_TYPE_AR6003:\n','	switch (ar->target_type) {\n	case TARGET_TYPE_AR6002:\n		board_data_size = AR6002_BOARD_DATA_SZ;\n		board_ext_data_size = 0;\n		break;\n	case TARGET_TYPE_AR6003:\n'),
 ('	ret = ath6kl_bmi_fast_download(ar, address, ar->fw, ar->fw_len);\n','''	/* AR6002 firmware is not compressed */
	if (ar->target_type == TARGET_TYPE_AR6002)
		ret = ath6kl_bmi_write(ar, address, ar->fw, ar->fw_len);
	else
		ret = ath6kl_bmi_fast_download(ar, address, ar->fw,
					       ar->fw_len);
'''),
 ('''	if (ar->target_type != TARGET_TYPE_AR6004) {
		address = ar->hw.app_start_override_addr;''','''	if (ar->target_type == TARGET_TYPE_AR6003) {
		address = ar->hw.app_start_override_addr;'''),
 ('''	if (ar->target_type != TARGET_TYPE_AR6003 &&
	    ar->target_type != TARGET_TYPE_AR6004)
		return -EINVAL;''','''	if (ar->target_type != TARGET_TYPE_AR6002 &&
	    ar->target_type != TARGET_TYPE_AR6003 &&
	    ar->target_type != TARGET_TYPE_AR6004)
		return -EINVAL;'''),
 ('''	if (ar->target_type != TARGET_TYPE_AR6004) {
		status = ath6kl_bmi_reg_write(ar, ATH6KL_ANALOG_PLL_REGISTER,''','''	if (ar->target_type == TARGET_TYPE_AR6002) {
		status = ath6kl_bmi_reg_write(ar, RTC_BASE_ADDRESS +
					      CPU_CLOCK_ADDRESS, 0);
		if (status)
			return status;
	} else if (ar->target_type != TARGET_TYPE_AR6004) {
		status = ath6kl_bmi_reg_write(ar, ATH6KL_ANALOG_PLL_REGISTER,'''),
 ('''	param = SM(LPO_CAL_ENABLE, 1);
	status = ath6kl_bmi_reg_write(ar, address, param);
''','''	param = SM(LPO_CAL_ENABLE, 1);
	if (ar->target_type == TARGET_TYPE_AR6002) {
		u32 ext_clk = 0;

		status = ath6kl_bmi_read_hi32(ar, hi_ext_clk_detected,
					      &ext_clk);
		ath6kl_dbg(ATH6KL_DBG_BOOT, "external clock: %u\\n", ext_clk);
		if (!status && !ext_clk)
			status = ath6kl_bmi_reg_write(ar, address, param);
	} else {
		status = ath6kl_bmi_reg_write(ar, address, param);
	}
'''),
 ('	param = options | 0x20;\n','''	param = options;
	/*
	 * AR6002: stay awake. About 30 ms after "ready" the firmware would
	 * sleep, and a diagnostic window write to the sleeping chip (see
	 * ath6kl_set_host_app_area()) gets no answer and hangs it for good.
	 */
	if (ar->target_type == TARGET_TYPE_AR6002)
		param |= ATH6KL_OPTION_SLEEP_DISABLE;
	else
		param |= 0x20;
'''))
# Firmware-Laenge ist nicht durch 4 teilbar: das Original kopiert bis zu 3 Bytes hinter dem Pufferende zum Chip
ed('bmi.c',
 ('''				/* align it with 4 bytes */
				len_remain = len_remain +
					     (4 - (len_remain & 3));
				memcpy(aligned_buf, src, len_remain);
				src = aligned_buf;
''','''				/* align it with 4 bytes, pad with zeros */
				memset(aligned_buf, 0, sizeof(aligned_buf));
				memcpy(aligned_buf, src, len_remain);
				src = aligned_buf;
				len = roundup(len, 4);
				len_remain = roundup(len_remain, 4);
'''),
 ('	if (le32_to_cpu(targ_info->version) == TARGET_VERSION_SENTINAL) {','''	ath6kl_dbg(ATH6KL_DBG_BOOT, "target info word 0x%08x credits %d\\n",
		   le32_to_cpu(targ_info->version), ar->bmi.cmd_credits);

	if (le32_to_cpu(targ_info->version) == TARGET_VERSION_SENTINAL) {'''))
# Statistik: Nachricht ist 4 Byte kuerzer, Signalstaerke (dBm, 16 Bit) an Byte 208 wie in Logitechs Treiber
ed('main.c',('''	if (len < sizeof(*tgt_stats))
		return;

	ath6kl_dbg(ATH6KL_DBG_TRC, "updating target stats\\n");
''','''	/* AR6002 firmware uses another layout, only the signal is needed */
	if (ar->target_type == TARGET_TYPE_AR6002) {
		if (len < 210)
			return;
		stats->cs_rssi = (s16)get_unaligned_le16(ptr + 208);
		goto done;
	}

	if (len < sizeof(*tgt_stats))
		return;

	ath6kl_dbg(ATH6KL_DBG_TRC, "updating target stats\\n");
'''),('''	stats->arp_matched = le32_to_cpu(tgt_stats->arp_stats.arp_matched);

''','''	stats->arp_matched = le32_to_cpu(tgt_stats->arp_stats.arp_matched);

done:
'''))
