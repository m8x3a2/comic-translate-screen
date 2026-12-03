/// A window narrower than this (a phone held upright) shows one panel at a
/// time: the pages, the page or the text, switched at the bottom; the top
/// bar takes two rows. New in this project (the Android port).
library;

import 'package:flutter/widgets.dart';

const phoneLayoutWidth = 600.0;

bool isPhoneLayout(BuildContext context) => MediaQuery.sizeOf(context).width < phoneLayoutWidth;
