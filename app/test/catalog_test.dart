import 'package:flutter_test/flutter_test.dart';
import 'package:cheems_launcher/catalog.dart';
void main() {
  test('parses official-shaped catalog and filters versions', () {
    final catalog = Catalog.parse('{"latest":{"release":"1.21","snapshot":"24w01a"},"versions":[{"id":"1.21","type":"release","releaseTime":"2024-01-01"},{"id":"24w01a","type":"snapshot","releaseTime":"2024-01-02"}]}');
    expect(catalog.release, '1.21');
    expect(catalog.search('', true).length, 1);
    expect(catalog.search('24W', false).single.id, '24w01a');
    expect(() => Catalog.parse('{}'), throwsA(anything));
  });
}
