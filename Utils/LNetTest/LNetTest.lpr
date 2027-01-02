program LNetTest;
// Localhost test of the LNet multiplayer backends (TCP server/clients, UDP LAN discovery)
// and of the bytes they put on the wire. Needs no game data. Run it with build.sh
{$I KaM_Remake.inc}

uses
  cthreads, Classes, SysUtils,
  Interfaces, // LCL is pulled in by the net units
  KM_Defaults, KM_CommonClasses, KM_CommonTypes, KM_NetTypes,
  KM_NetClient, KM_NetClientLNet, KM_NetServer, KM_NetServerLNet, KM_NetUDP, KM_NetUDPLNet;

const
  GAME_PORT = 56790;
  RAW_PORT = 56791;
  SCAN_PORT = 56792;
  BIG_SEND = 8 * 1024 * 1024;

type
  // One TKMNetClient and everything it has received
  TPeer = class
    Client: TKMNetClient;
    Index: TKMNetHandleIndex;
    Connected, ConnectFailed, Kicked: Boolean;
    Kinds: array of TKMNetMessageKind;
    Senders: array of TKMNetHandleIndex;
    Data: array of TBytes; // Payload without the message kind byte
    constructor Create;
    procedure Connect(aPort: Word);
    procedure OnConnect(Sender: TObject);
    procedure OnConnectFail(const aText: string);
    procedure OnForcedDisconnect(Sender: TObject);
    procedure OnReceive(aNetClient: TKMNetClient; aSender: SmallInt; aData: Pointer; aLength: Cardinal);
    procedure Send(aRecipient: TKMNetHandleIndex; aKind: TKMNetMessageKind; aStream: TKMemoryStream = nil);
    function Find(aKind: TKMNetMessageKind): Integer;
  end;

  // Catches what a client or server writes to the socket
  TRawSink = class
    Bytes: TBytes;
    procedure ServerData(aHandle: SmallInt; aData: Pointer; aLength: Cardinal);
    procedure ClientData(aData: Pointer; aLength: Cardinal);
    procedure Connected(Sender: TObject);
    procedure Ignore(Sender: TObject);
    procedure IgnoreHandle(aHandle: SmallInt);
    procedure Error(const aText: string);
    procedure Append(aData: Pointer; aLength: Cardinal);
  end;

  // Records the datagrams one side of the discovery sends
  TUdpSink = class
    Bytes: TBytes;
    procedure Receive(const aAddress: string; aData: Pointer; aLength: Cardinal);
  end;

  TScanner = class
    Found: Integer;
    Port: Word;
    Name: string;
    procedure Detected(const aAddress: string; const aPort: Word; const aName: string);
    procedure Error(const aText: string);
  end;

var
  Failures: Integer = 0;
  Server: TKMNetServer;
  Peers: TList;


procedure Check(aCondition: Boolean; const aName: string);
begin
  if aCondition then
    WriteLn('  ok   ', aName)
  else
  begin
    WriteLn('  FAIL ', aName);
    Inc(Failures);
  end;
end;


// One iteration of the "game loop"
procedure Tick;
var
  I: Integer;
begin
  if Server <> nil then Server.UpdateStateIdle;
  for I := 0 to Peers.Count - 1 do
    TPeer(Peers[I]).Client.UpdateStateIdle;
  CheckSynchronize; // The server flushes its packet queue from a TFPTimer
  Sleep(5);
end;


procedure Pump(aMilliseconds: Cardinal);
var
  start: QWord;
begin
  start := GetTickCount64;
  while GetTickCount64 - start < aMilliseconds do
    Tick;
end;


function WaitFor(aPeer: TPeer; aKind: TKMNetMessageKind; aTimeout: Cardinal = 2000): Integer;
var
  start: QWord;
begin
  start := GetTickCount64;
  repeat
    Result := aPeer.Find(aKind);
    if Result >= 0 then Exit;
    Tick;
  until GetTickCount64 - start > aTimeout;
end;


function Hex(const aBytes: TBytes): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(aBytes) do
    Result := Result + IntToHex(aBytes[I], 2) + ' ';
  Result := Trim(Result);
end;


{ TPeer }
constructor TPeer.Create;
begin
  inherited Create;
  Client := TKMNetClient.Create;
  Peers.Add(Self);
end;


procedure TPeer.Connect(aPort: Word);
begin
  Client.OnConnectSucceed := OnConnect;
  Client.OnConnectFailed := OnConnectFail;
  Client.OnForcedDisconnect := OnForcedDisconnect;
  Client.OnRecieveData := OnReceive;
  Client.ConnectTo('127.0.0.1', aPort);
end;


procedure TPeer.OnConnect(Sender: TObject);
begin
  Connected := True;
end;


procedure TPeer.OnConnectFail(const aText: string);
begin
  ConnectFailed := True;
end;


procedure TPeer.OnForcedDisconnect(Sender: TObject);
begin
  Kicked := True;
end;


procedure TPeer.OnReceive(aNetClient: TKMNetClient; aSender: SmallInt; aData: Pointer; aLength: Cardinal);
var
  N: Integer;
begin
  N := Length(Kinds);
  SetLength(Kinds, N + 1);
  SetLength(Senders, N + 1);
  SetLength(Data, N + 1);
  Kinds[N] := TKMNetMessageKind(PByte(aData)^);
  Senders[N] := aSender;
  SetLength(Data[N], aLength - 1);
  if aLength > 1 then
    Move((PByte(aData) + 1)^, Data[N][0], aLength - 1);

  if (Kinds[N] = mkIndexOnServer) and (aLength >= 3) then
    Index := PKMNetHandleIndex(PByte(aData) + 1)^;
end;


procedure TPeer.Send(aRecipient: TKMNetHandleIndex; aKind: TKMNetMessageKind; aStream: TKMemoryStream = nil);
var
  M: TKMemoryStream;
begin
  M := TKMemoryStreamBinary.Create;
  M.Write(aKind, SizeOf(aKind));
  if aStream <> nil then
    M.CopyFrom(aStream, 0);
  Client.SendData(Index, aRecipient, M.Memory, M.Size);
  M.Free;
end;


function TPeer.Find(aKind: TKMNetMessageKind): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(Kinds) do
    if Kinds[I] = aKind then Exit(I);
end;


{ TRawSink }
procedure TRawSink.Append(aData: Pointer; aLength: Cardinal);
var
  N: Integer;
begin
  N := Length(Bytes);
  SetLength(Bytes, N + Integer(aLength));
  Move(aData^, Bytes[N], aLength);
end;


procedure TRawSink.ServerData(aHandle: SmallInt; aData: Pointer; aLength: Cardinal);
begin
  Append(aData, aLength);
end;


procedure TRawSink.ClientData(aData: Pointer; aLength: Cardinal);
begin
  Append(aData, aLength);
end;


procedure TRawSink.Connected(Sender: TObject);
begin
end;


procedure TRawSink.Ignore(Sender: TObject);
begin
end;


procedure TRawSink.IgnoreHandle(aHandle: SmallInt);
begin
end;


procedure TRawSink.Error(const aText: string);
begin
end;


{ TUdpSink }
procedure TUdpSink.Receive(const aAddress: string; aData: Pointer; aLength: Cardinal);
begin
  SetLength(Bytes, aLength);
  Move(aData^, Bytes[0], aLength);
end;


{ TScanner }
procedure TScanner.Detected(const aAddress: string; const aPort: Word; const aName: string);
begin
  Inc(Found);
  Port := aPort;
  Name := aName;
end;


procedure TScanner.Error(const aText: string);
begin
  WriteLn('  UDP: ', aText);
end;


// A string on the wire: 2 byte length, then the ANSI chars
function WireStr(const aText: AnsiString): string;
var
  I: Integer;
begin
  Result := IntToHex(Lo(Word(Length(aText))), 2) + ' ' + IntToHex(Hi(Word(Length(aText))), 2);
  for I := 1 to Length(aText) do
    Result := Result + ' ' + IntToHex(Ord(aText[I]), 2);
end;


// Raw bytes are written out as literals: this is what a 32-bit Windows (Overbyte) build sends
procedure TestWireFormat;
const
  // [packet count] [sender=-4] [recipient=15] [length] [kind] [data]
  // mkNetProtocolVersion, then mkServerName 'Srv', then mkIndexOnServer 15
  VERSION_HEADER = '03 FC FF 0F 00 %s 00 07 '; // %s: length of the kind byte and the revision string
  AFTER_VERSION = ' FC FF 0F 00 06 00 09 03 00 53 72 76 '
    + 'FC FF 0F 00 03 00 04 0F 00';
  // [sender=15] [recipient=-4] [length=7] mkJoinRoom, room -1 (4 bytes), game revision 16487 (2 bytes)
  CLIENT_JOIN = '0F 00 FC FF 07 00 0A FF FF FF FF 67 40';
var
  sink: TRawSink;
  rawClient: TKMNetClientLNet;
  rawServer: TKMNetServerLNet;
  peer: TPeer;
  M: TKMemoryStream;
  I: Integer;
  big: TBytes;
  start: QWord;
  hello: string;
begin
  WriteLn('Wire format');
  hello := Format(VERSION_HEADER, [IntToHex(3 + Length(NET_PROTOCOL_REVISON), 2)])
    + WireStr(NET_PROTOCOL_REVISON) + AFTER_VERSION;

  sink := TRawSink.Create;
  rawClient := TKMNetClientLNet.Create;
  rawClient.OnError := sink.Error;
  rawClient.OnConnectSucceed := sink.Connected;
  rawClient.OnConnectFailed := sink.Error;
  rawClient.OnSessionDisconnected := sink.Ignore;
  rawClient.OnRecieveData := sink.ClientData;
  rawClient.ConnectTo('127.0.0.1', GAME_PORT);
  for I := 1 to 60 do
  begin
    rawClient.UpdateStateIdle;
    Tick;
  end;
  Check(Hex(sink.Bytes) = hello, 'server greeting: ' + Hex(sink.Bytes));
  rawClient.Disconnect;
  Pump(100);
  rawClient.Free;

  sink.Bytes := nil;
  rawServer := TKMNetServerLNet.Create;
  rawServer.OnError := sink.Error;
  rawServer.OnClientConnect := sink.IgnoreHandle;
  rawServer.OnClientDisconnect := sink.IgnoreHandle;
  rawServer.OnDataAvailable := sink.ServerData;
  rawServer.StartListening(RAW_PORT);

  peer := TPeer.Create;
  peer.Connect(RAW_PORT);
  for I := 1 to 60 do
  begin
    rawServer.UpdateStateIdle;
    Tick;
  end;
  peer.Index := 15;
  M := TKMemoryStreamBinary.Create;
  I := -1;
  M.Write(I);
  M.Write(TKMGameRevision(16487));
  peer.Send(NET_ADDRESS_SERVER, mkJoinRoom, M);
  M.Free;
  for I := 1 to 60 do
  begin
    rawServer.UpdateStateIdle;
    Tick;
  end;
  Check(Hex(sink.Bytes) = CLIENT_JOIN, 'client mkJoinRoom: ' + Hex(sink.Bytes));

  // More than the socket takes in one go, sent once: the rest must follow on its own
  sink.Bytes := nil;
  SetLength(big, BIG_SEND);
  for I := 0 to BIG_SEND - 1 do
    big[I] := Byte(I * 13);
  peer.Client.SendData(peer.Index, NET_ADDRESS_HOST, @big[0], MAX_PACKET_SIZE); // Fill some first
  rawClient := TKMNetClientLNet.Create;
  rawClient.OnError := sink.Error;
  rawClient.OnConnectSucceed := sink.Connected;
  rawClient.OnConnectFailed := sink.Error;
  rawClient.OnSessionDisconnected := sink.Ignore;
  rawClient.OnRecieveData := sink.ClientData;
  rawClient.ConnectTo('127.0.0.1', RAW_PORT);
  for I := 1 to 60 do
  begin
    rawClient.UpdateStateIdle;
    rawServer.UpdateStateIdle;
    Tick;
  end;
  sink.Bytes := nil;
  rawClient.SendData(@big[0], BIG_SEND);
  start := GetTickCount64;
  while (Length(sink.Bytes) < BIG_SEND) and (GetTickCount64 - start < 15000) do
  begin
    rawClient.UpdateStateIdle;
    rawServer.UpdateStateIdle;
  end;
  Check((Length(sink.Bytes) = BIG_SEND) and CompareMem(@sink.Bytes[0], @big[0], BIG_SEND),
    Format('client delivers %d of %d bytes', [Length(sink.Bytes), BIG_SEND]));
  rawClient.Disconnect;
  rawClient.Free;
  peer.Client.Disconnect;
  Peers.Remove(peer);
  rawServer.Free;
  sink.Free;
end;


procedure TestLobby;
const
  BULK_COUNT = 500;
  BULK_SIZE = 1000;
  BIG_SIZE = 20000;
var
  host, joiner: TPeer;
  M: TKMemoryStream;
  I, K, room, received, first: Integer;
  intact: Boolean;
  nick: AnsiString;
  buf: array of Byte;
  start: QWord;

  procedure JoinRoom(aPeer: TPeer);
  begin
    M := TKMemoryStreamBinary.Create;
    room := 0;
    M.Write(room);
    M.Write(TKMGameRevision(GAME_REVISION_NUM));
    aPeer.Send(NET_ADDRESS_SERVER, mkJoinRoom, M);
    M.Free;
  end;

begin
  WriteLn('Lobby');
  host := TPeer.Create;
  host.Connect(GAME_PORT);
  Check(WaitFor(host, mkIndexOnServer) >= 0, 'host is greeted by the server');
  JoinRoom(host);
  Check(WaitFor(host, mkConnectedToRoom) >= 0, 'host joins the room');

  joiner := TPeer.Create;
  joiner.Connect(GAME_PORT);
  Check(WaitFor(joiner, mkIndexOnServer) >= 0, 'joiner is greeted by the server');
  JoinRoom(joiner);
  I := WaitFor(joiner, mkConnectedToRoom);
  Check((I >= 0) and (PKMNetHandleIndex(@joiner.Data[I][0])^ = host.Index), 'joiner is told who the host is');

  // The host/joiner handshake is relayed through the server
  joiner.Send(NET_ADDRESS_HOST, mkAskForAuth);
  Check(WaitFor(host, mkAskForAuth) >= 0, 'host receives mkAskForAuth');
  host.Send(joiner.Index, mkAuthChallenge);
  Check(WaitFor(joiner, mkAuthChallenge) >= 0, 'joiner receives mkAuthChallenge');
  M := TKMemoryStreamBinary.Create;
  M.WriteA('Joiner');
  joiner.Send(NET_ADDRESS_HOST, mkAskToJoin, M);
  M.Free;
  I := WaitFor(host, mkAskToJoin);
  nick := '';
  if I >= 0 then
    SetString(nick, PAnsiChar(@host.Data[I][2]), PWord(@host.Data[I][0])^);
  Check((I >= 0) and (nick = 'Joiner') and (host.Senders[I] = joiner.Index), 'host receives mkAskToJoin with the nickname');
  host.Send(joiner.Index, mkAllowToJoin);
  Check(WaitFor(joiner, mkAllowToJoin) >= 0, 'joiner is allowed to join');

  // A burst bigger than one socket read, followed by silence: everything must still arrive
  first := Length(host.Kinds);
  SetLength(buf, BULK_SIZE);
  for I := 0 to BULK_COUNT - 1 do
  begin
    for K := 0 to BULK_SIZE - 1 do
      buf[K] := Byte(I + K);
    M := TKMemoryStreamBinary.Create;
    M.WriteBuffer(buf[0], BULK_SIZE);
    joiner.Send(NET_ADDRESS_HOST, mkFileChunk, M);
    M.Free;
  end;
  SetLength(buf, BIG_SIZE);
  for K := 0 to BIG_SIZE - 1 do
    buf[K] := Byte(K * 7);
  M := TKMemoryStreamBinary.Create;
  M.WriteBuffer(buf[0], BIG_SIZE);
  joiner.Send(NET_ADDRESS_HOST, mkTextChat, M);
  M.Free;
  WaitFor(host, mkTextChat, 10000);

  received := 0;
  intact := True;
  for I := first to High(host.Kinds) do
    if host.Kinds[I] = mkFileChunk then
    begin
      intact := intact and (Length(host.Data[I]) = BULK_SIZE);
      if intact then
        for K := 0 to BULK_SIZE - 1 do
          intact := intact and (host.Data[I][K] = Byte(received + K));
      Inc(received);
    end;
  Check((received = BULK_COUNT) and intact, Format('%d/%d chunks arrive in order and intact', [received, BULK_COUNT]));
  I := host.Find(mkTextChat);
  Check((I >= 0) and (Length(host.Data[I]) = BIG_SIZE) and CompareMem(@host.Data[I][0], @buf[0], BIG_SIZE), '20 000 byte packet arrives intact');

  // The server must not block the game loop while there is nothing to do
  start := GetTickCount64;
  for I := 1 to 20 do
    Server.UpdateStateIdle;
  Check(GetTickCount64 - start < 100, Format('20 idle server polls take %d ms', [GetTickCount64 - start]));

  // Host leaves: the joiner is told and becomes the host
  host.Client.Disconnect;
  Check(WaitFor(joiner, mkClientLost) >= 0, 'joiner is told the host left');
  Check(WaitFor(joiner, mkReassignHost) >= 0, 'joiner is made the host');

  // Server stops: the client notices
  Server.StopListening;
  Pump(500);
  Check(joiner.Kicked, 'client notices the server is gone');

  joiner.Client.Disconnect;
  Peers.Remove(joiner);
  Peers.Remove(host);
end;


procedure TestConnectFailure;
var
  peer: TPeer;
  start: QWord;
begin
  WriteLn('Connection errors');
  peer := TPeer.Create;
  peer.Connect(1); // Nothing listens there
  start := GetTickCount64;
  while not peer.ConnectFailed and (GetTickCount64 - start < 2000) do
    Tick;
  Check(peer.ConnectFailed and not peer.Connected, 'refused connection is reported as failed');
  peer.Client.Disconnect;
  Peers.Remove(peer);
end;


procedure TestDiscoveryBytes;
const
  // Both start with 'KaM Remake' and the protocol revision
  MAGIC = '0A 00 4B 61 4D 20 52 65 6D 61 6B 65 ';
  SCAN_TAIL = ' 04 00 73 63 61 6E'; // 'scan'
  // 'announce', game port 56790, server name 'Srv'
  ANNOUNCE_TAIL = ' 08 00 61 6E 6E 6F 75 6E 63 65 D6 DD 03 00 53 72 76';
var
  sink: TUdpSink;
  raw: TKMNetUDPLNet;
  announce: TKMNetUDPAnnounce;
  scan: TKMNetUDPScan;
  request: TBytes;
  I: Integer;
begin
  WriteLn('LAN discovery');
  sink := TUdpSink.Create;

  raw := TKMNetUDPLNet.Create;
  raw.OnRecieveData := sink.Receive;
  raw.Listen(SERVER_DEFAULT_UDP_ANNOUNCE_PORT);
  scan := TKMNetUDPScan.Create(SCAN_PORT);
  scan.ScanForServers;
  for I := 1 to 60 do
  begin
    raw.UpdateStateIdle;
    Sleep(5);
  end;
  Check(Hex(sink.Bytes) = MAGIC + WireStr(NET_PROTOCOL_REVISON) + SCAN_TAIL, 'scan packet: ' + Hex(sink.Bytes));
  request := sink.Bytes;
  scan.Free;
  raw.Free;

  sink.Bytes := nil;
  announce := TKMNetUDPAnnounce.Create(SCAN_PORT);
  announce.StartAnnouncing(GAME_PORT, 'Srv', True);
  raw := TKMNetUDPLNet.Create;
  raw.OnRecieveData := sink.Receive;
  raw.Listen(SCAN_PORT);
  if request <> nil then
    raw.SendPacket('127.0.0.1', SERVER_DEFAULT_UDP_ANNOUNCE_PORT, @request[0], Length(request));
  for I := 1 to 60 do
  begin
    announce.UpdateStateIdle;
    raw.UpdateStateIdle;
    Sleep(5);
  end;
  Check(Hex(sink.Bytes) = MAGIC + WireStr(NET_PROTOCOL_REVISON) + ANNOUNCE_TAIL, 'announce packet: ' + Hex(sink.Bytes));
  announce.Free;
  raw.Free;
  sink.Free;
end;


procedure TestDiscovery;
var
  announce: TKMNetUDPAnnounce;
  scan: TKMNetUDPScan;
  listener: TScanner;
  I, K: Integer;
begin
  listener := TScanner.Create;
  announce := TKMNetUDPAnnounce.Create(SCAN_PORT);
  announce.OnError := listener.Error;
  announce.StartAnnouncing(GAME_PORT, 'Srv', True);
  scan := TKMNetUDPScan.Create(SCAN_PORT);
  scan.OnError := listener.Error;
  scan.OnServerDetected := listener.Detected;

  // The second scan is what pressing "Refresh" does
  for I := 1 to 2 do
  begin
    listener.Found := 0;
    listener.Port := 0;
    listener.Name := '';
    scan.ScanForServers;
    for K := 1 to 100 do
    begin
      announce.UpdateStateIdle;
      scan.UpdateStateIdle;
      Sleep(5);
    end;
    Check((listener.Found >= 1) and (listener.Port = GAME_PORT) and (listener.Name = 'Srv'), 'scan ' + IntToStr(I) + ' finds the server');
    scan.TerminateScan;
  end;

  scan.Free;
  announce.Free;
  listener.Free;
end;


begin
  Peers := TList.Create;
  Server := TKMNetServer.Create(4, 60, '', '', 5);
  Server.StartListening(GAME_PORT, 'Srv');

  TestWireFormat;
  TestLobby;
  FreeAndNil(Server);
  TestConnectFailure;
  TestDiscoveryBytes;
  TestDiscovery;

  if Failures = 0 then
    WriteLn('All passed')
  else
    WriteLn(Failures, ' FAILED');
  ExitCode := Ord(Failures > 0);
end.
