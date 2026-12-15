// SPDX-License-Identifier: GPL-2.0-only
/*
 * Fix second stylus button on Turing Tablet T410 (3866:f106).
 *
 * The pen report descriptor declares the second barrel button as
 * usage 0x43 (Tip Switch 2), which hid-input maps to BTN_TOUCH and
 * drops as a duplicate of Tip Switch (0x42).  Remap it to usage 0x5a
 * (Secondary Barrel Switch) so hid-input exposes it as BTN_STYLUS2.
 */
#include <linux/hid.h>
#include <linux/module.h>

static const __u8 *turing_report_fixup(struct hid_device *hdev, __u8 *rdesc,
				       unsigned int *rsize)
{
	unsigned int i;

	for (i = 0; i + 1 < *rsize; i++) {
		if (rdesc[i] == 0x09 && rdesc[i + 1] == 0x43) {
			rdesc[i + 1] = 0x5a;
			hid_info(hdev, "turing: remapped stylus button usage 0x43 -> 0x5a\n");
		}
	}
	return rdesc;
}

static int turing_probe(struct hid_device *hdev,
			const struct hid_device_id *id)
{
	int ret;

	hdev->quirks |= HID_QUIRK_INPUT_PER_APP;

	ret = hid_parse(hdev);
	if (ret) {
		hid_err(hdev, "parse failed\n");
		return ret;
	}

	ret = hid_hw_start(hdev, HID_CONNECT_DEFAULT);
	if (ret) {
		hid_err(hdev, "hw start failed\n");
		return ret;
	}

	return 0;
}

static int turing_reset_resume(struct hid_device *hdev)
{
	if (hdev->claimed & HID_CLAIMED_INPUT)
		hidinput_reset_resume(hdev);
	return 0;
}

static const struct hid_device_id turing_devices[] = {
	{ HID_USB_DEVICE(0x3866, 0xf106) },
	{ }
};
MODULE_DEVICE_TABLE(hid, turing_devices);

static struct hid_driver turing_driver = {
	.name = "hid-turing",
	.id_table = turing_devices,
	.report_fixup = turing_report_fixup,
	.probe = turing_probe,
	.reset_resume = turing_reset_resume,
};
module_hid_driver(turing_driver);

MODULE_DESCRIPTION("HID driver fix for Turing Tablet T410 stylus buttons");
MODULE_LICENSE("GPL");
