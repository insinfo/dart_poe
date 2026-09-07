// Port of org.apache.poi.hmef.attribute.TNEFProperty
library;

/// Represents TNEF attribute IDs and levels according to [MS-OXTNEF].
class TNEFProperty {
  final int id;
  final int type;
  final String name;
  final String? mapiName;

  const TNEFProperty(this.id, this.type, this.name, [this.mapiName]);

  // Types
  static const int typeTriples = 0x0000;
  static const int typeString = 0x0001;
  static const int typeText = 0x0002;
  static const int typeDate = 0x0003;
  static const int typeShort = 0x0004;
  static const int typeLong = 0x0005;
  static const int typeByte = 0x0006;
  static const int typeWord = 0x0007;
  static const int typeDword = 0x0008;

  // Levels
  static const int levelMessage = 0x01;
  static const int levelAttachment = 0x02;

  // Standard TNEF Properties
  static const TNEFProperty idAidOwner = TNEFProperty(0x0008, typeLong, 'AidOwner', 'PR_OWNER_APPT_ID');
  static const TNEFProperty idAttachCreateDate = TNEFProperty(0x8012, typeDate, 'AttachCreateDate', 'PR_CREATION_TIME');
  static const TNEFProperty idAttachData = TNEFProperty(0x800F, typeByte, 'AttachData', 'PR_ATTACH_DATA_BIN');
  static const TNEFProperty idAttachment = TNEFProperty(0x9005, typeByte, 'Attachment');
  static const TNEFProperty idAttachMetafile = TNEFProperty(0x8011, typeByte, 'AttachMetafile');
  static const TNEFProperty idAttachModifyDate = TNEFProperty(0x8013, typeDate, 'AttachModifyDate', 'PR_LAST_MODIFICATION_TIME');
  static const TNEFProperty idAttachRenderData = TNEFProperty(0x9002, typeByte, 'AttachRenderData');
  static const TNEFProperty idAttachTitle = TNEFProperty(0x8010, typeString, 'AttachTitle', 'PR_ATTACH_FILENAME');
  static const TNEFProperty idBody = TNEFProperty(0x800C, typeText, 'Body', 'PR_BODY');
  static const TNEFProperty idDateEnd = TNEFProperty(0x0007, typeDate, 'DateEnd');
  static const TNEFProperty idDateModified = TNEFProperty(0x8020, typeDate, 'DateModified', 'PR_LAST_MODIFICATION_TIME');
  static const TNEFProperty idDateReceived = TNEFProperty(0x8021, typeDate, 'DateReceived', 'PR_MESSAGE_DELIVERY_TIME');
  static const TNEFProperty idDateSent = TNEFProperty(0x8022, typeDate, 'DateSent', 'PR_CLIENT_SUBMIT_TIME');
  static const TNEFProperty idDateStart = TNEFProperty(0x0006, typeDate, 'DateStart');
  static const TNEFProperty idFrom = TNEFProperty(0x8000, typeTriples, 'From', 'PR_SENDER_NAME');
  static const TNEFProperty idMapiProperties = TNEFProperty(0x9003, typeByte, 'MapiProperties');
  static const TNEFProperty idMessageClass = TNEFProperty(0x8008, typeWord, 'MessageClass', 'PR_MESSAGE_CLASS');
  static const TNEFProperty idMessageId = TNEFProperty(0x8009, typeString, 'MessageId', 'PR_MESSAGE_IDENTIFIER');
  static const TNEFProperty idMessageStatus = TNEFProperty(0x8007, typeByte, 'MessageStatus', 'PR_MESSAGE_FLAGS');
  static const TNEFProperty idNull = TNEFProperty(0x0000, typeTriples, 'Null');
  static const TNEFProperty idOriginalMessageClass = TNEFProperty(0x0006, typeWord, 'OriginalMessageClass', 'PR_ORIGINAL_MESSAGE_CLASS');
  static const TNEFProperty idOwner = TNEFProperty(0x0000, typeByte, 'Owner');
  static const TNEFProperty idPriority = TNEFProperty(0x800D, typeShort, 'Priority', 'PR_IMPORTANCE');
  static const TNEFProperty idSubject = TNEFProperty(0x8004, typeString, 'Subject', 'PR_SUBJECT');

  static const List<TNEFProperty> all = [
    idAidOwner,
    idAttachCreateDate,
    idAttachData,
    idAttachment,
    idAttachMetafile,
    idAttachModifyDate,
    idAttachRenderData,
    idAttachTitle,
    idBody,
    idDateEnd,
    idDateModified,
    idDateReceived,
    idDateSent,
    idDateStart,
    idFrom,
    idMapiProperties,
    idMessageClass,
    idMessageId,
    idMessageStatus,
    idNull,
    idOriginalMessageClass,
    idOwner,
    idPriority,
    idSubject,
  ];

  static TNEFProperty getById(int id, int type) {
    for (final prop in all) {
      if (prop.id == id) return prop;
    }
    return TNEFProperty(id, type, 'Unknown_0x${id.toRadixString(16)}');
  }

  @override
  String toString() => '$name (0x${id.toRadixString(16)}, type 0x${type.toRadixString(16)})';
}
