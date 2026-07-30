// Port of org.apache.poi.xssf.model.CommentsTable
library;

import '../../common/xml/dom.dart';
import '../../ss/usermodel/client_anchor.dart';
import '../../ss/util/cell_address.dart';
import '../usermodel/xssf_comment.dart';
import '../usermodel/xssf_relation.dart';

class CommentsTable {
  final List<String> _authors = [];
  final Map<String, XSSFComment> _commentMap = {}; // address string ('A1') -> comment

  CommentsTable();

  List<String> get authors => List.unmodifiable(_authors);
  Iterable<XSSFComment> get comments => _commentMap.values;
  int get numberOfComments => _commentMap.length;

  int findAuthor(String author) {
    var idx = _authors.indexOf(author);
    if (idx < 0) {
      _authors.add(author);
      idx = _authors.length - 1;
    }
    return idx;
  }

  String getAuthor(int authorId) {
    if (authorId >= 0 && authorId < _authors.length) {
      return _authors[authorId];
    }
    return '';
  }

  XSSFComment? findCellComment(CellAddress address) {
    return _commentMap[address.formatAsString()];
  }

  XSSFComment newComment(
    CellAddress address, {
    String author = '',
    String text = '',
    ClientAnchor? anchor,
  }) {
    final ref = address.formatAsString();
    final authorId = findAuthor(author);
    final comment = XSSFComment(
      commentsTable: this,
      address: address,
      authorId: authorId,
      text: text,
      clientAnchor: anchor,
    );
    _commentMap[ref] = comment;
    return comment;
  }

  void removeComment(CellAddress address) {
    _commentMap.remove(address.formatAsString());
  }

  static CommentsTable parse(String xml) {
    final table = CommentsTable();
    final root = XmlDocument.parse(xml).rootElement;

    final authorsEl = root.firstChild('authors');
    if (authorsEl != null) {
      for (final aEl in authorsEl.childrenNamed('author')) {
        table._authors.add(aEl.text);
      }
    }
    if (table._authors.isEmpty) table._authors.add('');

    final commentListEl = root.firstChild('commentList');
    if (commentListEl != null) {
      for (final cEl in commentListEl.childrenNamed('comment')) {
        final refStr = cEl.getAttribute('ref');
        if (refStr == null) continue;
        final authorId = int.tryParse(cEl.getAttribute('authorId') ?? '0') ?? 0;
        final textEl = cEl.firstChild('text');
        final text = textEl?.text ?? '';

        final address = CellAddress.parse(refStr);
        final comment = XSSFComment(
          commentsTable: table,
          address: address,
          authorId: authorId,
          text: text,
        );
        table._commentMap[refStr] = comment;
      }
    }
    return table;
  }

  String toXmlString() {
    final root = XmlElement('comments', [
      XmlAttribute('xmlns', XSSFRelation.nsSpreadsheetMl),
    ]);

    final authorsEl = XmlElement('authors');
    for (final author in (_authors.isEmpty ? [''] : _authors)) {
      authorsEl.add(XmlElement('author', null, [XmlText(author)]));
    }
    root.add(authorsEl);

    final commentListEl = XmlElement('commentList');
    for (final comment in _commentMap.values) {
      final commentEl = XmlElement('comment', [
        XmlAttribute('ref', comment.address.formatAsString()),
        XmlAttribute('authorId', '${comment.authorId}'),
      ]);

      final textEl = XmlElement('text', null, [
        XmlElement('r', null, [
          XmlElement('t', null, [XmlText(comment.string)]),
        ]),
      ]);
      commentEl.add(textEl);
      commentListEl.add(commentEl);
    }
    root.add(commentListEl);

    final doc = XmlDocument(
      declaration: XmlDeclaration(version: '1.0', encoding: 'UTF-8', standalone: 'yes'),
      children: [root],
    );
    return doc.toXmlString();
  }
}
