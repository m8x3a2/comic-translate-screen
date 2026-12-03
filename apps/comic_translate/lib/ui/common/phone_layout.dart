/// A window narrower than this (a phone held upright) shows one panel at a
/// time: the pages, the page or the text, switched at the bottom; the top
/// bar takes two rows. New in this project (the Android port).
library;

import 'package:flutter/widgets.dart';

const phoneLayoutWidth = 600.0;

/// The narrowest window the computer's layout fits (its toolbars): between
/// [phoneLayoutWidth] and this the program is drawn a little smaller instead
/// ([AppScale]), or a little larger in the phone's layout.
const desktopMinWidth = 900.0;

bool isPhoneLayout(BuildContext context) => MediaQuery.sizeOf(context).width < phoneLayoutWidth;
