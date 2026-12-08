from logging import Logger
from typing import Iterable
from grpclib import GRPCError
import grpclib
import grpclib.client
from grpclib.const import Status as GrpcStatus

import clapshot_grpc.proto.clapshot.organizer as org

import sqlalchemy
from sqlalchemy.orm import sessionmaker


async def connect_back_to_server(
        server_info: org.ServerInfo,
        organizer_name: str,
        organizer_version: Iterable,   # (major, minor, patch)
        organizer_description: str,
        hard_dependencies: list[org.OrganizerDependency],
        log: Logger) -> org.OrganizerOutboundStub:
    """
    Connect Organizer back to the Clapshot server, using the TCP or Unix socket
    address provided in the handshake.
    """
    try:
        try:
            organizer_version = tuple(int(x) for x in organizer_version)
            assert len(organizer_version) == 3
        except ValueError:
            raise ValueError("organizer_version must be a tuple of 3 int-castable numbers (major, minor, patch)")

        if tcp := server_info.backchannel.tcp:
            backchannel = grpclib.client.Channel(host=tcp.host, port=tcp.port)
        else:
            backchannel = grpclib.client.Channel(path=server_info.backchannel.unix.path)

        log.debug("Connecting back to Clapshot server...")
        oos = org.OrganizerOutboundStub(backchannel)
        await oos.handshake(org.OrganizerInfo(
            version=org.SemanticVersionNumber(major=organizer_version[0], minor=organizer_version[1], patch=organizer_version[2]),
            name=organizer_name,
            description=organizer_description,
            hard_dependencies=hard_dependencies,
        ))
        log.debug("Clapshot server connected.")
        return oos

    except ConnectionRefusedError as e:
        log.error(f"Return connection to Clapshot server refused: {e}")
        raise GRPCError(GrpcStatus.UNKNOWN, "Failed to connect back to you (the Clapshot server)")



async def open_database(db_info: org.Database, debug_sql: bool, log: Logger) -> tuple[sqlalchemy.Engine, sqlalchemy.orm.sessionmaker]:
    """
    Open the SQLite database specified in the server info, make a new session factory and return both.
    If debug_sql is True, SQLalchemy will log queries.
    All connections will have necessary pragmas applied (foreign keys, WAL, etc.)
    """
    assert db_info.type == org.DatabaseDatabaseType.SQLITE, "Only SQLite is supported."

    log.debug(f"Opening SQLite database at '{db_info.endpoint}'")
    db = sqlalchemy.create_engine(f"sqlite:///{db_info.endpoint}", connect_args={'timeout': 30}, echo=debug_sql)
    db_new_session = sessionmaker(bind=db)

    # For every connection, enable foreign keys. SQLite doesn't enforce them by default.
    # Do not run wal_checkpoint(TRUNCATE) here: it takes an exclusive lock on every
    # new connection and deadlocks with concurrent organizer writes ("database is locked").
    def apply_pragmas(connection, _):
        for pragma in '''
            PRAGMA foreign_keys = ON;
            PRAGMA journal_mode = WAL;
            PRAGMA wal_autocheckpoint = 1000;
            PRAGMA synchronous = NORMAL;
            PRAGMA busy_timeout = 30000;
        '''.split(';'):
            connection.execute(pragma)

    # pysqlite starts read transactions lazily and then tries to upgrade them to a
    # write lock. Under the server's concurrent writes that fails immediately with
    # SQLITE_BUSY instead of waiting for busy_timeout. Taking the write lock up
    # front with BEGIN IMMEDIATE makes concurrent writes queue instead of deadlock.
    def disable_pysqlite_implicit_begin(dbapi_connection, _):
        dbapi_connection.isolation_level = None

    def begin_immediate(connection):
        connection.exec_driver_sql('BEGIN IMMEDIATE')

    sqlalchemy.event.listen(db, 'connect', disable_pysqlite_implicit_begin)
    sqlalchemy.event.listen(db, 'connect', apply_pragmas)
    sqlalchemy.event.listen(db, 'begin', begin_immediate)
    return db, db_new_session
