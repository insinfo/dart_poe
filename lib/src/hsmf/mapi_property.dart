// Port of org.apache.poi.hsmf.datatypes.MAPIProperty
library;

class MAPIProperty {
  MAPIProperty._();

  static const int subject = 0x0037;
  static const int clientSubmitTime = 0x0039;
  static const int sentRepresentingName = 0x0042;
  static const int conversationTopic = 0x0070;
  static const int senderEmailAddress = 0x0C1F;
  static const int displayBcc = 0x0E02;
  static const int displayCc = 0x0E03;
  static const int displayTo = 0x0E04;
  static const int messageDeliveryTime = 0x0E06;
  static const int body = 0x1000;
  static const int bodyHtml = 0x1013;

  // Attachment properties
  static const int attachData = 0x3701;
  static const int attachLongFilename = 0x3704;
  static const int attachFilename = 0x3707;
  static const int attachMimeTag = 0x370E;

  // Recipient properties
  static const int recipientDisplayName = 0x3001;
  static const int recipientEmailAddress = 0x39FE;

  // Property types
  static const int typeAnsiString = 0x001E;
  static const int typeUnicodeString = 0x001F;
  static const int typeSystime = 0x0040;
  static const int typeBinary = 0x0102;
}
