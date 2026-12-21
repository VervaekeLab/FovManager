classdef (SharedTestFixtures = {fixtures.SourcePathFixture}) TestInventory < matlab.unittest.TestCase
%TestInventory Verify the inventory records and how the inventory relates them.

    methods (Test)
        function addedRecordsAreRelatedThroughParentIds(testCase)
            [inventory, records] = TestInventory.createExampleInventory();

            testCase.verifyEqual(inventory.getSubject("1234"), records.subject);
            testCase.verifyEqual(inventory.getWindows("1234"), records.window);
            testCase.verifyEqual(inventory.getFovs(records.window.WindowId), [records.fov1, records.fov2]);
            testCase.verifyEqual(inventory.getSessions(records.fov1.FovId), records.session1);
            testCase.verifyEqual(inventory.getInjections("1234"), records.injection);
            testCase.verifyEqual(inventory.getAnnotations("1234"), records.annotation);
            testCase.verifyEmpty(inventory.getWindows("9999"));
            testCase.verifyEmpty(inventory.getSubject("9999"));
        end

        function idsAreGeneratedWithAPrefix(testCase)
            [~, records] = TestInventory.createExampleInventory();

            testCase.verifyMatches(records.window.WindowId, "^window-[0-9a-f]{8}$");
            testCase.verifyMatches(records.fov1.FovId, "^fov-[0-9a-f]{8}$");
            testCase.verifyMatches(records.injection.InjectionId, "^injection-[0-9a-f]{8}$");
            testCase.verifyMatches(records.annotation.AnnotationId, "^annotation-[0-9a-f]{8}$");
            testCase.verifyNotEqual(records.fov1.FovId, records.fov2.FovId);
        end

        function givenIdIsKept(testCase)
            inventory = fovmanager.Inventory();
            inventory.add(fovmanager.model.Subject("1234"));
            window = fovmanager.model.CranialWindow("1234", WindowId="window-left");

            inventory.add(window);

            testCase.verifyEqual(window.WindowId, "window-left");
        end

        function idsCannotBeChangedOutsideTheInventory(testCase)
            subject = fovmanager.model.Subject("1234");
            window = fovmanager.model.CranialWindow("1234");

            testCase.verifyError(@() setProperty(subject, "SubjectId", "5678"), ...
                "MATLAB:class:SetProhibited");
            testCase.verifyError(@() setProperty(window, "SubjectId", "5678"), ...
                "MATLAB:class:SetProhibited");
        end

        function duplicateIdsAreRejected(testCase)
            [inventory, records] = TestInventory.createExampleInventory();

            testCase.verifyError(@() inventory.add(fovmanager.model.Subject("1234")), ...
                "fovmanager:Inventory:DuplicateId");
            testCase.verifyError(@() inventory.add(fovmanager.model.CranialWindow("1234", ...
                WindowId=records.window.WindowId)), "fovmanager:Inventory:DuplicateId");
            testCase.verifyError(@() inventory.add(fovmanager.model.ImagingSession( ...
                "m1234-20240131-01", records.fov1.FovId)), "fovmanager:Inventory:DuplicateId");
        end

        function sessionCanBelongToSeveralFieldsOfView(testCase)
            [inventory, records] = TestInventory.createExampleInventory();
            secondRecord = inventory.add(fovmanager.model.ImagingSession( ...
                "m1234-20240131-01", records.fov2.FovId));

            [sessions, fovs, windows, subjects] = inventory.findSession("m1234-20240131-01");

            testCase.verifyEqual(sessions, [records.session1, secondRecord]);
            testCase.verifyEqual(fovs, [records.fov1, records.fov2]);
            testCase.verifyEqual(windows, [records.window, records.window]);
            testCase.verifyEqual(subjects, [records.subject, records.subject]);
        end

        function unknownSessionIsNotFound(testCase)
            inventory = TestInventory.createExampleInventory();

            [sessions, fovs, windows, subjects] = inventory.findSession("m0000-20000101-01");

            testCase.verifyEmpty(sessions);
            testCase.verifyEmpty(fovs);
            testCase.verifyEmpty(windows);
            testCase.verifyEmpty(subjects);
        end

        function recordWithoutParentIsRejected(testCase)
            inventory = fovmanager.Inventory();

            testCase.verifyError(@() inventory.add(fovmanager.model.CranialWindow("1234")), ...
                "fovmanager:Inventory:MissingParent");
            testCase.verifyError(@() inventory.add(fovmanager.model.ImagingSession("s1", "fov-x")), ...
                "fovmanager:Inventory:MissingParent");
        end

        function recordIsAddedOnce(testCase)
            inventory = fovmanager.Inventory();
            subject = inventory.add(fovmanager.model.Subject("1234"));

            testCase.verifyError(@() inventory.add(subject), "fovmanager:Inventory:AlreadyAdded");
        end

        function sessionTableHasARowPerSessionRecord(testCase)
            [inventory, records] = TestInventory.createExampleInventory();

            sessionTable = inventory.sessionTable();

            testCase.verifyEqual(height(sessionTable), 2);
            testCase.verifyEqual(sessionTable.Properties.VariableNames, ...
                {'SessionId', 'FovId', 'WindowId', 'SubjectId', 'FovCenterML', ...
                 'FovCenterAP', 'SessionDepthUm', 'FovDepthUm', 'RoiCount'});
            row = sessionTable(sessionTable.SessionId == "m1234-20240131-01", :);
            testCase.verifyEqual(row.FovId, records.fov1.FovId);
            testCase.verifyEqual(row.SubjectId, "1234");
            testCase.verifyEqual([row.FovCenterML, row.FovCenterAP], [2.2, -3.1]);
            testCase.verifyEqual(row.SessionDepthUm, 250);
            testCase.verifyEqual(row.FovDepthUm, NaN);
            testCase.verifyEqual(row.RoiCount, 42);
        end

        function emptyInventoryHasEmptySessionTable(testCase)
            sessionTable = fovmanager.Inventory().sessionTable();

            testCase.verifyEqual(height(sessionTable), 0);
            testCase.verifyEqual(width(sessionTable), 9);
        end

        function removingASubjectRemovesEverythingBelowIt(testCase)
            [inventory, records] = TestInventory.createExampleInventory();
            removedRecords = {};
            listener = addlistener(inventory, "RecordRemoved", ...
                @(~, eventData) appendRecord(eventData.Record)); %#ok<NASGU>

            inventory.remove(records.subject);

            testCase.verifyEmpty(inventory.Subjects);
            testCase.verifyEmpty(inventory.Windows);
            testCase.verifyEmpty(inventory.Fovs);
            testCase.verifyEmpty(inventory.Sessions);
            testCase.verifyEmpty(inventory.Injections);
            testCase.verifyEmpty(inventory.Annotations);
            testCase.verifyEqual(numel(removedRecords), 8);
            testCase.verifyEqual(removedRecords{end}, records.subject, ...
                "A subject is removed after the records below it.");

            function appendRecord(record)
                removedRecords{end+1} = record;
            end
        end

        function removingAFieldOfViewKeepsItsSiblings(testCase)
            [inventory, records] = TestInventory.createExampleInventory();

            inventory.remove(records.fov1);

            testCase.verifyEqual(inventory.Fovs, records.fov2);
            testCase.verifyEqual(inventory.Sessions, records.session2);
        end

        function removingTheDisplayedSessionClearsIt(testCase)
            [inventory, records] = TestInventory.createExampleInventory();
            records.fov1.DisplayedSessionId = records.session1.SessionId;

            inventory.remove(records.session1);

            testCase.verifyEqual(records.fov1.DisplayedSessionId, "");
        end

        function recordNotInInventoryCannotBeRemoved(testCase)
            inventory = fovmanager.Inventory();

            testCase.verifyError(@() inventory.remove(fovmanager.model.Subject("1234")), ...
                "fovmanager:Inventory:NotInInventory");
        end

        function renamingASubjectRenamesTheRecordsFiledUnderIt(testCase)
            [inventory, records] = TestInventory.createExampleInventory();

            inventory.renameSubject("1234", "5678");

            testCase.verifyEqual(records.subject.SubjectId, "5678");
            testCase.verifyEqual(inventory.getWindows("5678"), records.window);
            testCase.verifyEqual(inventory.getInjections("5678"), records.injection);
            testCase.verifyEqual(inventory.getAnnotations("5678"), records.annotation);
            testCase.verifyEmpty(inventory.getWindows("1234"));
            testCase.verifyEqual(height(inventory.sessionTable()), 2);
            testCase.verifyEqual(unique(inventory.sessionTable().SubjectId), "5678");
        end

        function renamingToATakenIdIsRejected(testCase)
            [inventory, records] = TestInventory.createExampleInventory();
            inventory.add(fovmanager.model.Subject("5678"));

            testCase.verifyError(@() inventory.renameSubject("1234", "5678"), ...
                "fovmanager:Inventory:DuplicateId");
            testCase.verifyEqual(records.subject.SubjectId, "1234");
            testCase.verifyEqual(records.window.SubjectId, "1234");
            testCase.verifyError(@() inventory.renameSubject("9999", "1"), ...
                "fovmanager:Inventory:NotInInventory");
        end

        function addingARecordNotifiesListeners(testCase)
            inventory = fovmanager.Inventory();
            addedRecords = {};
            listener = addlistener(inventory, "RecordAdded", ...
                @(~, eventData) appendRecord(eventData.Record)); %#ok<NASGU>

            subject = inventory.add(fovmanager.model.Subject("1234"));

            testCase.verifyEqual(addedRecords, {subject});

            function appendRecord(record)
                addedRecords{end+1} = record;
            end
        end

        function fovImageIsItsOwnOrTheDisplayedSessions(testCase)
            [inventory, records] = TestInventory.createExampleInventory();

            testCase.verifyEmpty(inventory.getFovImage(records.fov1));

            records.fov1.DisplayedSessionId = records.session1.SessionId;
            testCase.verifyEqual(inventory.getFovImage(records.fov1), records.session1.Image);

            records.fov1.Image = uint8(7);
            testCase.verifyEqual(inventory.getFovImage(records.fov1), uint8(7));
        end
    end

    methods (Static, Access = private)
        function [inventory, records] = createExampleInventory()
        %createExampleInventory One subject with a window of two FoVs, each with a session
            inventory = fovmanager.Inventory();
            records.subject = inventory.add(fovmanager.model.Subject("1234", Label="HB-7"));
            records.window = inventory.add(fovmanager.model.CranialWindow("1234", ...
                Shape="Round 2.5mm", Center=[2, -3]));
            records.fov1 = inventory.add(fovmanager.model.FieldOfView( ...
                records.window.WindowId, Center=[2.2, -3.1]));
            records.fov2 = inventory.add(fovmanager.model.FieldOfView( ...
                records.window.WindowId, Center=[1.8, -2.9]));
            records.session1 = inventory.add(fovmanager.model.ImagingSession( ...
                "m1234-20240131-01", records.fov1.FovId, DepthUm=250, RoiCount=42, ...
                Image=uint8(magic(4))));
            records.session2 = inventory.add(fovmanager.model.ImagingSession( ...
                "m1234-20240201-01", records.fov2.FovId));
            records.injection = inventory.add(fovmanager.model.InjectionSite("1234", ...
                Substance="AAV", Center=[1, -1]));
            records.annotation = inventory.add(fovmanager.model.Annotation("1234", Name="note"));
        end
    end
end

function setProperty(record, propertyName, value)
    record.(propertyName) = value;
end
