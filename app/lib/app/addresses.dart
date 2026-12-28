// The filter of a page is in its address (`?f=`), so that going back, or a
// shared link, finds it again.

/// [path] with [filter]
String filteredAddress(String path, Enum? filter) => filter == null ? path : '$path?f=${filter.name}';

/// the one of [values] in [address]; null = everything
T? filterIn<T extends Enum>(Uri address, List<T> values) => values.asNameMap()[address.queryParameters['f']];
