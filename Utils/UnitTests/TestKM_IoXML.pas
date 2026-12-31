unit TestKM_IoXML;
interface
uses
  TestFramework,
  Classes, SysUtils, KM_IoXML;

type
  // Test loading XML files which hold no elements
  TestKMIoXML = class(TTestCase)
  strict private
    fFileName: string;
    procedure WriteFile(const aContent: AnsiString);
    procedure CheckLoadsAsEmpty(const aContent: AnsiString; const aMsg: string);
  public
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEmptyFile;
    procedure TestWhitespaceOnlyFile;
    procedure TestDeclarationOnlyFile;
    procedure TestDeclarationAndWhitespaceFile;
    procedure TestDeclarationWithBomFile;
    procedure TestRootElementStillParsed;
  end;

implementation


procedure TestKMIoXML.SetUp;
begin
  // Written next to the test runner, so the path is valid on every platform
  fFileName := ExtractFilePath(ParamStr(0)) + 'TestKM_IoXML_tmp.xml';
end;


procedure TestKMIoXML.TearDown;
begin
  if FileExists(fFileName) then
    DeleteFile(fFileName);
end;


procedure TestKMIoXML.WriteFile(const aContent: AnsiString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(fFileName, fmCreate);
  try
    if aContent <> '' then
      F.WriteBuffer(aContent[1], Length(aContent));
  finally
    F.Free;
  end;
end;


procedure TestKMIoXML.CheckLoadsAsEmpty(const aContent: AnsiString; const aMsg: string);
var
  Doc: TKMXmlDocument;
begin
  WriteFile(aContent);
  Doc := TKMXmlDocument.Create;
  try
    // Must not raise EXMLReadError, the root is created as for a missing file
    Doc.LoadFromFile(fFileName);
    Check(Doc.Root <> nil, aMsg + ': root is missing');
  finally
    Doc.Free;
  end;
end;


procedure TestKMIoXML.TestEmptyFile;
begin
  CheckLoadsAsEmpty('', 'Zero-byte file');
end;


procedure TestKMIoXML.TestWhitespaceOnlyFile;
begin
  CheckLoadsAsEmpty('   ', 'Spaces only');
  CheckLoadsAsEmpty(#13#10#9' '#10, 'CRLF, tab and LF only');
end;


procedure TestKMIoXML.TestDeclarationOnlyFile;
begin
  CheckLoadsAsEmpty('<?xml version="1.0" encoding="UTF-8"?>', 'Declaration only');
end;


procedure TestKMIoXML.TestDeclarationAndWhitespaceFile;
begin
  CheckLoadsAsEmpty('<?xml version="1.0" encoding="UTF-8"?>'#13#10, 'Declaration with trailing CRLF');
  CheckLoadsAsEmpty(#13#10'  <?xml version="1.0"?>  '#10, 'Declaration with surrounding whitespace');
end;


procedure TestKMIoXML.TestDeclarationWithBomFile;
begin
  CheckLoadsAsEmpty(#$EF#$BB#$BF'<?xml version="1.0" encoding="UTF-8"?>'#13#10, 'Declaration after UTF-8 BOM');
  CheckLoadsAsEmpty(#$EF#$BB#$BF, 'UTF-8 BOM only');
end;


procedure TestKMIoXML.TestRootElementStillParsed;
var
  Doc: TKMXmlDocument;
begin
  // Real content must still be read, not treated as empty
  WriteFile('<?xml version="1.0" encoding="UTF-8"?>'#13#10'<Root><Item>5</Item></Root>');
  Doc := TKMXmlDocument.Create;
  try
    Doc.LoadFromFile(fFileName);
    Check(Doc.Root <> nil, 'Root is missing');
    Check(Doc.Root.ChildNodes.Count > 0, 'Child elements were not loaded');
  finally
    Doc.Free;
  end;
end;


initialization
  RegisterTest(TestKMIoXML);

end.
